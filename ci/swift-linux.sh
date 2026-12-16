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
for attempt in 1 2 3 4; do
    if curl -fsSL --retry 3 https://www.swift.org/keys/all-keys.asc | gpg --batch --import; then break; fi
    sleep 3
done
curl -fsSL --retry 3 "$base/$name.tar.gz.sig" -o swift.sig
curl -fsSL --retry 3 "$base/$name.tar.gz" -o swift.tar.gz
gpg --batch --verify swift.sig swift.tar.gz
tar -xzf swift.tar.gz
echo "$RUNNER_TEMP/$name/usr/bin" >> "$GITHUB_PATH"
