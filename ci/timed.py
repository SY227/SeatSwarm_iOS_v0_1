"""macOS has no built-in timeout command. Bound this QA subprocess only."""
import os
import signal
import subprocess
import sys
import time

limit, command = int(sys.argv[1]), sys.argv[2:]
try:
    child = subprocess.Popen(command, start_new_session=True)
except OSError as error:
    sys.exit(f"Could not start {command[0]}: {error}")
try:
    sys.exit(child.wait(timeout=limit))
except subprocess.TimeoutExpired:
    print(f"QA timed out after {limit}s: {command[:3]}", file=sys.stderr, flush=True)
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(child.pid, sig)
        except ProcessLookupError:
            break
        except PermissionError:
            # macOS may place protected helpers in the same process group.
            # Signal only our child when a whole-group signal is disallowed.
            try:
                child.send_signal(sig)
            except (ProcessLookupError, PermissionError):
                break
        if sig == signal.SIGTERM:
            time.sleep(1)
    sys.exit(124)
