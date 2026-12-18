"""FFmpeg 6 prints the start of the last 100 ms R128 block as its progress time."""
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.audio import drive_check as drive

job = next(j for j in drive.jobs() if j[0] == 'sting-ferry')


def clean_meter_with_progress(pts, samples):
    # Decode the actual file, then supply the progress format from Ubuntu 24.04.
    real = subprocess.run
    def simulate(command, **kwargs):
        response = real(command, **kwargs)
        response.stderr += f'\ntime=00:00:{pts:05.2f}\n'.encode()
        if response.stdout is not None:
            response.stdout = response.stdout[:2*samples]
        return response
    with patch.object(subprocess, 'run', simulate):
        return drive.meter(job)


if not clean_meter_with_progress(3.90, 128000):
    sys.exit('INV-190 FAIL · a complete four-second clip was rejected at PTS 3.90')
if clean_meter_with_progress(4.00, 124800):
    sys.exit('INV-190 FAIL · a 100 ms short clip was accepted at PTS 4.00')
print('INV-190 PASS · 128000 decoded frames accepted, 124800 rejected regardless of progress time')
