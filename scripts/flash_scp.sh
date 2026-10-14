#!/usr/bin/env bash
# Flash the stock MIUI 14 SCP firmware to the active slot via fastboot.
#
# Get scp.img from the official package (not committed, it is proprietary):
#   payload-dumper-go -p scp -o out miui_CAMELLIA_V14.0.2.0.TKSCNXM_3b9393dc62_13.0.zip
#
#   scripts/flash_scp.sh out/scp.img
#
# Writing scp_* from Android with dd is silently dropped (UFS write protection);
# fastboot is required. Back up the current partitions first.
set -euo pipefail

IMG=${1:?usage: flash_scp.sh path/to/scp.img}
BACKUP_DIR=${BACKUP_DIR:-backup}
mkdir -p "$BACKUP_DIR"

slot=$(adb shell getprop ro.boot.slot_suffix | tr -d '\r')
[ -n "$slot" ] || { echo "cannot read active slot"; exit 1; }

for s in _a _b; do
  adb shell "su -c 'dd if=/dev/block/by-name/scp$s of=/data/local/tmp/scp$s.img bs=1M 2>/dev/null; chmod 644 /data/local/tmp/scp$s.img'"
  adb pull "/data/local/tmp/scp$s.img" "$BACKUP_DIR/scp$s.orig.img" >/dev/null
  adb shell "su -c 'rm /data/local/tmp/scp$s.img'"
done
echo "backed up scp_a/scp_b to $BACKUP_DIR/ (active slot: $slot)"

adb reboot bootloader
until fastboot devices | grep -q .; do sleep 2; done
fastboot flash "scp$slot" "$IMG"
fastboot reboot
