#!/bin/bash
# Use the official signed release on the hosted Ubuntu VM. Docker Hub
# throttles anonymous pulls from shared runner IPs before checkout.
set -euo pipefail
command -v make python3 clang gpg
version="$(cat .swift-version)"
test "$version" = 6.0.3
if swift --version | grep -Fq "Swift version $version "; then exit 0; fi
base="https://download.swift.org/swift-$version-release/ubuntu2404/swift-$version-RELEASE"
name="swift-$version-RELEASE-ubuntu24.04"
cd "$RUNNER_TEMP"
export GNUPGHOME
GNUPGHOME="$(mktemp -d)"
key=52BB7E3DE28A71BE22EC05FFEF80A866B47A981F
for source in "https://www.swift.org/keys/all-keys.asc" \
        "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x$key" \
        "https://keys.openpgp.org/vks/v1/by-fingerprint/$key"; do
    if curl -fsSL --retry 2 --max-time 25 "$source" | gpg --batch --import \
        && gpg --list-keys "$key" > /dev/null; then break; fi
done
curl -fsSL --retry 3 "$base/$name.tar.gz.sig" -o swift.sig
curl -fsSL --retry 3 "$base/$name.tar.gz" -o swift.tar.gz
gpg --batch --verify --status-fd 1 swift.sig swift.tar.gz | grep -F "VALIDSIG $key "
sha256sum swift.tar.gz
tar -xzf swift.tar.gz
echo "$RUNNER_TEMP/$name/usr/bin" >> "$GITHUB_PATH"
