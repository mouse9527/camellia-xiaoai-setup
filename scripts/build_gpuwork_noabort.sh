#!/usr/bin/env bash
# Build the gpuwork_noabort Magisk module from the device's own libgpuwork.so.
#
# The library is proprietary and ROM-specific, so it is never committed: pull it from
# the phone or pass a local copy.
#
#   scripts/build_gpuwork_noabort.sh                 # pull from connected device
#   scripts/build_gpuwork_noabort.sh path/to/libgpuwork.so
#
# Requires: python3, zip (and adb when pulling).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/dist"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

LIB_ON_DEVICE=/system/lib64/libgpuwork.so

if [ $# -ge 1 ]; then
  cp "$1" "$WORK/orig.so"
else
  adb pull "$LIB_ON_DEVICE" "$WORK/orig.so" >/dev/null
fi

# GpuWork::initialize() builds a BpfMapRO for each gpuWork map and calls abortOnMismatch(true)
# before checking the fd. On the 4.14 kernel bpfloader can't load gpuWork.o, the maps don't
# exist, the fd is -1 and gpuservice aborts, gets restarted by init, and loops every ~5s.
# NOP the two abortOnMismatch calls so initialize() takes its existing "fd < 0 -> log and
# return" path instead. The caller ignores the result, so gpuservice keeps running without
# GPU work-period stats.
python3 - "$WORK/orig.so" "$WORK/libgpuwork.so" <<'EOF'
import hashlib, sys
src, dst = sys.argv[1], sys.argv[2]
data = bytearray(open(src, 'rb').read())

ORIG_MD5 = 'f8beeba045046af9b6f750cd3036ac7d'     # OS2.0.5.0.VNOCNXM port
PATCHED_MD5 = '5bf7e8214c669d633a70550b1a350781'
NOP = bytes.fromhex('1f2003d5')
# (file offset, expected bl instruction): bl abortOnMismatch for gpu_work_map / gpu_work_global_data
SITES = [(0x42f0, 'd4090094'), (0x4450, 'd00a0094')]

md5 = hashlib.md5(data).hexdigest()
if md5 == PATCHED_MD5:
    print('note: input lib is already patched (gpuwork_noabort is active on the device); reusing it', file=sys.stderr)
elif md5 != ORIG_MD5:
    sys.exit(f'unexpected libgpuwork.so md5 {md5}; offsets are only verified for {ORIG_MD5}')
else:
    for off, expected in SITES:
        cur = data[off:off + 4].hex()
        if cur != expected:
            sys.exit(f'unexpected bytes at 0x{off:x}: {cur} (want {expected})')
        data[off:off + 4] = NOP
    assert hashlib.md5(data).hexdigest() == PATCHED_MD5

open(dst, 'wb').write(data)
EOF

MOD="$WORK/module"
mkdir -p "$MOD/system/lib64"
cp "$ROOT/modules/gpuwork_noabort/module.prop" "$ROOT/modules/gpuwork_noabort/customize.sh" \
   "$ROOT/modules/gpuwork_noabort/service.sh" "$MOD/"
cp "$WORK/libgpuwork.so" "$MOD/system/lib64/"

mkdir -p "$OUT"
rm -f "$OUT/gpuwork_noabort.zip"
(cd "$MOD" && zip -qr "$OUT/gpuwork_noabort.zip" .)
echo "$OUT/gpuwork_noabort.zip"
