#!/bin/bash
# Use the official signed release on the hosted Ubuntu VM. Docker Hub
# throttles anonymous pulls from shared runner IPs before checkout.
set -euo pipefail
command -v make python3 clang sha256sum
# Only the hosted RG-1 job runs the installation meters on this Ubuntu image.
if [[ "${GITHUB_ACTIONS:-}" == true && "${GITHUB_JOB:-}" == props ]]; then
    if ! (command -v ffmpeg && command -v ffprobe && python3 -c 'import numpy'); then
        sudo apt-get update
        sudo apt-get install -y --no-install-recommends python3-numpy ffmpeg
        /usr/bin/python3 -c 'import numpy'
    fi
fi
version="$(cat .swift-version)"
test "$version" = 6.0.3
if swift --version | grep -Fq "Swift version $version "; then exit 0; fi
base="https://download.swift.org/swift-$version-release/ubuntu2404/swift-$version-RELEASE"
name="swift-$version-RELEASE-ubuntu24.04"
cd "$RUNNER_TEMP"
curl -fsSL --retry 3 "$base/$name.tar.gz" -o swift.tar.gz
# Signed by Swift 6.x (52BB7E3DE28A71BE22EC05FFEF80A866B47A981F).
# Digest verified independently on the portable, deep and swarm runners
# at 328bfcd. Never depend on a live keyserver for a frozen toolchain.
echo "33e923609f6d89ee455af0a017ae4941ce16878c4940882cbf6a1656de294e8b  swift.tar.gz" | sha256sum --check
tar -xzf swift.tar.gz
echo "$RUNNER_TEMP/$name/usr/bin" >> "$GITHUB_PATH"
