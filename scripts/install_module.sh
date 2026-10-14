#!/usr/bin/env bash
# Install one or more Magisk module zips on the connected device (needs root).
#   scripts/install_module.sh dist/charge_limit.zip [more.zip ...]
# A reboot is required afterwards for the modules to take effect.
set -euo pipefail

for z in "$@"; do
  name=$(basename "$z")
  adb push "$z" "/data/local/tmp/$name" >/dev/null
  adb shell "su -c 'magisk --install-module /data/local/tmp/$name && rm /data/local/tmp/$name'"
done
