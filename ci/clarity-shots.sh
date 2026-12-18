#!/bin/bash
# Render both revisions with the same test-only child viewports. Keep the source tree pristine.
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd -P)"
revision="${1:-after}"
template="${2:-$src}"
[[ $revision == before || $revision == after ]]
out="$src/.ios-build/clarity-$revision"
mkdir -p "$out"
root="$(mktemp -d "${TMPDIR:-/tmp}/clarity-capture.XXXXXXXX")"
trap 'rm -rf "$root"' EXIT
rsync -a --exclude='.git' --exclude='.build' --exclude='.ios-build' --exclude='dist' "$template/" "$root/"
cd "$root"
cp "$src/ci/ClarityShots.swift" app/Debug/
python3 - "$revision" <<'PY'
import plistlib,sys
from pathlib import Path
def patch(f,needle,replace):
    p=Path(f)
    s=p.read_text()
    assert s.count(needle)==1,needle
    p.write_text(s.replace(needle,replace))
host=Path('app/AppDelegate.swift')
delegate=host.read_text()
start=delegate.index('        #if DEBUG', delegate.index('self.controller = controller'))
end=delegate.index('        window.makeKeyAndVisible()', start)
host.write_text(delegate[:start]+'        window.rootViewController = ClarityHost(controller)\n'+delegate[end:])
patch("app/Debug/FrameAudit.swift",'return SKView(frame: .zero)','return ClarityCanvas(frame: .zero)')
patch('app/Debug/Tour.swift','            showTourStop(documents)\n        } catch', '            clarityGallery(documents)\n        } catch')
if sys.argv[1]=='after':
    patch('app/AppDelegate.swift','        let controller = RideController()',"""        let saved = try! PropertyListEncoder().encode(["stamps": StoryBook.all])
        UserDefaults.standard.register(defaults: ["seatSwarm.stories.v1": saved])
        let controller = RideController()""")
    # Expose only the simulator's private routing slot, in this throwaway copy.
    patch('app/RideController.swift','private var commuter: CommuterRoute?', 'var commuter: CommuterRoute?')
    patch('app/Debug/ClarityShots.swift','                    #if CLARITY_AFTER','                    #if targetEnvironment(simulator)')
    patch('app/Debug/ClarityShots.swift','#if MODES_AFTER','#if targetEnvironment(simulator)')
info=Path('app/Info.plist')
values=plistlib.loads(info.read_bytes())
values['UISupportedInterfaceOrientations~ipad']=values['UISupportedInterfaceOrientations']
values['UIRequiresFullScreen']=True
values['UIInterfaceOrientation~ipad']='UIInterfaceOrientationLandscapeRight'
info.write_bytes(plistlib.dumps(values))
PY
python3 -B tools/make_project.py
ROOT="$root"
source ci/xcode-common.sh
exec 3>&2
SEAT_QA_LIMITS=1
export SIMULATOR_DEVICE="${SIMULATOR_DEVICE:-iPad Pro 13-inch}"
seat_setup clarity
seat_install Debug
documents="$(xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)/Documents"
mkdir -p "$documents"
for profile in iPhone SE iPad narrow; do
    rm -f "$documents"/Clarity{Ready,Ack,Window}.txt
    seat_launch -qaTour -qaClarity "$profile"
    previous=''
    limit=$((SECONDS + 300))
    while (( SECONDS < limit )); do
        name="$(cat "$documents/ClarityReady.txt" 2>/dev/null || :)"
        if [[ -z $name || $name == "$previous" ]]; then sleep 0.3; continue; fi
        if [[ $name == done ]]; then break; fi
        [[ "$name" == "$profile"-* ]] || { echo "$name"; exit 1; }
        seat_limit 150 xcrun simctl io "$SIM_ID" screenshot "$LOGS/screen.png"
        orientation="$(cat "$documents/ClarityWindow.txt")"
        [[ $orientation == portrait || $orientation == landscape ]]
        # Also save the complete simulator image before applying any crop.
        mkdir -p "$out/native"
        sips -s format jpeg -s formatOptions 95 "$LOGS/screen.png" --out "$out/native/raw-$name.jpg" >/dev/null
        printf %s "$name" > "$documents/.ack"
        mv "$documents/.ack" "$documents/ClarityAck.txt"
        previous="$name"
        limit=$((SECONDS + 210))
        # simctl may already have rendered the child upright, independently
        # of the window orientation. Inspect the original raster before cropping.
        sips -s format bmp "$LOGS/screen.png" --out "$LOGS/child.bmp" >/dev/null
        crop="$(python3 -B "$src/ci/viewport_crop.py" "$LOGS/child.bmp" "$profile")"
        read -r y x h w rotate <<< "$crop"
        echo "$name window=$orientation child=${w}x${h} offset=$x,$y rotate=$rotate"
        sips -c "$h" "$w" --cropOffset "$y" "$x" "$LOGS/screen.png" --out "$LOGS/crop.png" >/dev/null
        shot="$LOGS/crop.png"
        if [[ $rotate == 1 ]]; then
            sips -r -90 "$shot" --out "$LOGS/out.png" >/dev/null
            shot="$LOGS/out.png"
        fi
        sips -Z 1250 -s format jpeg -s formatOptions 87 "$shot" --out "$out/$name.jpg" >/dev/null
    done
    [[ $name == done ]] || { echo "Failed to finish $profile after $previous"; exit 1; }
    cp "$documents/$profile"-*.json "$out/"
done

# One pass on the source checkout, not the temporary viewport host. No
# concurrent simulator work can distort the profiles measured after RG-2.
if [[ "$revision" == after ]]; then
    seat_limit 30 xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID"
    cd "$src"
    SIMULATOR_DEVICE='' bash docs/evidence/ost-v2-install/swarm/live.sh "$out/ost-swarm"
fi
