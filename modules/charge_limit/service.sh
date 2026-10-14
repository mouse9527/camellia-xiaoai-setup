#!/system/bin/sh
# Hysteresis charge limiter: stop charging at >= HIGH, resume at <= LOW.
B=/sys/class/power_supply/battery
HIGH=80
LOW=60

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done

while true; do
  cap=$(cat $B/capacity)
  sus=$(cat $B/input_suspend)
  if [ "$cap" -ge "$HIGH" ] && [ "$sus" = "0" ]; then
    echo 1 > $B/input_suspend
  elif [ "$cap" -le "$LOW" ] && [ "$sus" = "1" ]; then
    echo 0 > $B/input_suspend
  fi
  sleep 60
done
