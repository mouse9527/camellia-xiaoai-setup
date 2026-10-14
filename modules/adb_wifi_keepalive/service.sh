#!/system/bin/sh
PORT=5555

until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done

while true; do
  [ "$(settings get global development_settings_enabled)" = "1" ] || settings put global development_settings_enabled 1
  [ "$(settings get global adb_enabled)" = "1" ] || settings put global adb_enabled 1
  # Never expire authorized keys.
  [ "$(settings get global adb_allowed_connection_time)" = "0" ] || settings put global adb_allowed_connection_time 0

  if [ "$(getprop service.adb.tcp.port)" != "$PORT" ]; then
    setprop service.adb.tcp.port $PORT
    setprop ctl.restart adbd
  fi
  sleep 60
done
