"""Print one installed iPhone UDID. Create a simulator only if needed."""
import json
import os
import re
import subprocess
import sys


def run(*args):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True).strip()


def model_rank(name):
    match = re.search(r"iPhone (\d+)", name)
    return (int(match.group(1)) if match else 0, name.endswith(" Pro"), " Pro" in name, name)


def choose(inventory, wanted):
    options = []
    runtimes = []
    for runtime in inventory["runtimes"]:
        rid = runtime["identifier"]
        if ".SimRuntime.iOS-" not in rid or not runtime.get("isAvailable", True):
            continue
        version = tuple(map(int, re.findall(r"\d+", runtime["version"])))
        if version < (16,):
            continue
        runtimes.append((version, runtime))
        for device in inventory.get("devices", {}).get(rid, []):
            name, udid = device["name"], device["udid"]
            model = device.get("deviceTypeIdentifier", name)
            if "iPhone" not in model or not device.get("isAvailable", True):
                continue
            if wanted and wanted.lower() not in (name.lower(), udid.lower()):
                continue
            options.append((device.get("state") == "Booted", version, model_rank(name), udid,
                            name, runtime["name"]))
    if options:
        _, _, _, udid, name, os_name = max(options)
        print(f"Using {name} ({os_name})", file=sys.stderr)
        return udid
    if wanted:
        sys.exit(f"No available iPhone on iOS 16+ matches {wanted!r}. Check xcrun simctl list devices available.")
    if not runtimes:
        sys.exit("Install an iOS 16 or newer Simulator runtime in Xcode Settings, then retry.")
    # New Xcode installations may have an iOS runtime but no created phones.
    for _, runtime in sorted(runtimes, key=lambda row: row[0], reverse=True):
        models = [m for m in runtime.get("supportedDeviceTypes", [])
                  if m.get("name", "").startswith("iPhone") and "identifier" in m]
        if models:
            model = max(models, key=lambda m: model_rank(m["name"]))
            print(f"Creating {model['name']} ({runtime['name']})", file=sys.stderr)
            return run("create", model["name"], model["identifier"], runtime["identifier"])
    sys.exit("Add an iPhone simulator in Xcode > Window > Devices and Simulators, then retry.")


if __name__ == "__main__":
    try:
        print(choose(json.loads(run("list", "--json")), os.getenv("SIMULATOR_DEVICE", "").strip()))
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Simulator inventory could not be loaded ({exc}). Open Xcode once to finish setup.")
