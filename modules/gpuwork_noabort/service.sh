#!/system/bin/sh
# Clear the tombstones and AEE dumps left by the old gpuservice crash loop.
# With the patched libgpuwork no new ones are produced, so this is a one-shot cleanup per boot.
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
sleep 60
rm -f /data/tombstones/tombstone_*
rm -rf /data/aee_exp/*
