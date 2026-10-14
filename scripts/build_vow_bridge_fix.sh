#!/usr/bin/env bash
# Build the vow_bridge_fix Magisk module from the device's own mediatek-services.jar.
#
# The jar is proprietary and ROM-specific, so it is never committed: pull it from
# the phone (adb, root not needed for reading) or pass a local copy.
#
#   scripts/build_vow_bridge_fix.sh                 # pull from connected device
#   scripts/build_vow_bridge_fix.sh path/to/mediatek-services.jar
#
# Requires: apktool, python3, zip, unzip (and adb when pulling).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/dist"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

JAR_ON_DEVICE=/system_ext/framework/mediatek-services.jar
SMALI_CLASS=smali/com/mediatek/server/MtkSystemServerImpl.smali

if [ $# -ge 1 ]; then
  cp "$1" "$WORK/orig.jar"
else
  adb pull "$JAR_ON_DEVICE" "$WORK/orig.jar" >/dev/null
fi

apktool d -r -f -o "$WORK/smali" "$WORK/orig.jar" >/dev/null

if grep -q "patched: force true" "$WORK/smali/$SMALI_CLASS"; then
  echo "note: input jar is already patched (vow_bridge_fix is active on the device); rebuilding from it" >&2
fi

# isVowPDKSupported() gates the start of VoiceWakeupBridgeService (vow_bridge).
# The vendor audio HAL on this port reports MTK_VOW_MAX_PDK_NUMBER=0, so force it true.
python3 - "$WORK/smali/$SMALI_CLASS" <<'EOF'
import re, sys
path = sys.argv[1]
src = open(path).read()
patched = '''.method private isVowPDKSupported(Landroid/content/Context;)Z
    .locals 2

    const-string v0, "MtkSystemServerImpl"

    const-string v1, "[isVowPDKSupported] patched: force true"

    invoke-static {v0, v1}, Landroid/util/Slog;->i(Ljava/lang/String;Ljava/lang/String;)I

    const/4 v0, 0x1

    return v0
.end method'''
src, n = re.subn(r'\.method private isVowPDKSupported\(Landroid/content/Context;\)Z.*?\.end method',
                 patched, src, flags=re.S)
if n != 1:
    sys.exit(f"expected exactly one isVowPDKSupported method, found {n}")
open(path, 'w').write(src)
EOF

apktool b -o "$WORK/patched.jar" "$WORK/smali" >/dev/null

# Repack: patched classes.dex + the original manifest, stored uncompressed like the stock jar.
mkdir -p "$WORK/jar"
(cd "$WORK/jar" && unzip -q "$WORK/orig.jar" META-INF/MANIFEST.MF && unzip -q -o "$WORK/patched.jar" classes.dex \
  && zip -q -0 -X "$WORK/mediatek-services.jar" classes.dex META-INF/MANIFEST.MF)

MOD="$WORK/module"
mkdir -p "$MOD/system/system_ext/framework"
cp "$ROOT/modules/vow_bridge_fix/module.prop" "$ROOT/modules/vow_bridge_fix/customize.sh" "$MOD/"
cp "$WORK/mediatek-services.jar" "$MOD/system/system_ext/framework/"

mkdir -p "$OUT"
rm -f "$OUT/vow_bridge_fix.zip"
(cd "$MOD" && zip -qr "$OUT/vow_bridge_fix.zip" .)
echo "$OUT/vow_bridge_fix.zip"
