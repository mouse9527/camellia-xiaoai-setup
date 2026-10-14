#!/usr/bin/env bash
# Zip the script-only Magisk modules into dist/.
# vow_bridge_fix and gpuwork_noabort are built separately (scripts/build_vow_bridge_fix.sh,
# scripts/build_gpuwork_noabort.sh) because they patch the device's own jar / .so.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/dist"
mkdir -p "$OUT"

for m in charge_limit clock_autostart adb_wifi_keepalive; do
  rm -f "$OUT/$m.zip"
  (cd "$ROOT/modules/$m" && zip -qr "$OUT/$m.zip" .)
  echo "$OUT/$m.zip"
done
