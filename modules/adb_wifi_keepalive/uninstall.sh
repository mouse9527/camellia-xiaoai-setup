#!/system/bin/sh
setprop service.adb.tcp.port -1
setprop ctl.restart adbd
