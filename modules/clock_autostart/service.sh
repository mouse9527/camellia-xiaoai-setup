#!/system/bin/sh
CLOCK=com.mouse.clock/.ClockActivity
IDLE_MS=180000   # bring the clock back after 3 minutes without touches
CHECK_S=30

clock_on_top() {
  dumpsys activity activities | grep -m1 topResumedActivity | grep -q com.mouse.clock
}

# XiaoAi talks through an overlay, so check whether it is speaking or listening instead of the top activity.
XIAOAI_UID=$(dumpsys package com.miui.voiceassist | grep -m1 -oE "userId=[0-9]+" | cut -d= -f2)
xiaoai_busy() {
  # Speaking: an active playback stream owned by XiaoAi.
  dumpsys audio | grep "state:started" | grep -q "u/pid:$XIAOAI_UID/" && return 0
  # Listening: an AP-side mic input is open (DSP wake-word detection does not open one).
  dumpsys media.audio_flinger | grep -A3 "^Input thread" | grep -q "Standby: no" && return 0
  return 1
}

idle_ms() {
  last=$(dumpsys power | grep -m1 mLastUserActivityTime | grep -oE "[0-9]+$")
  now=$(awk '{printf "%d", $1 * 1000}' /proc/uptime)
  echo $((now - last))
}

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
# Let SystemUI and the keyguard come up first so the clock lands on top.
sleep 15

# Retry a few times: the keyguard can appear after our first launch.
i=0
while [ $i -lt 6 ]; do
  am start -n $CLOCK >/dev/null 2>&1
  # Lock screen has no PIN on this device, so dismissing it is just a swipe.
  wm dismiss-keyguard >/dev/null 2>&1
  sleep 5
  clock_on_top && break
  i=$((i + 1))
done

while true; do
  sleep $CHECK_S
  [ "$(dumpsys power | grep -m1 -oE "mWakefulness=[A-Za-z]+")" = "mWakefulness=Awake" ] || continue
  clock_on_top && continue
  xiaoai_busy && continue
  [ "$(idle_ms)" -ge $IDLE_MS ] || continue
  wm dismiss-keyguard >/dev/null 2>&1
  am start -n $CLOCK >/dev/null 2>&1
done
