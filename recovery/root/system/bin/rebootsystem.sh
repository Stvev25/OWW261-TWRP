#!/system/bin/sh
# TWRP 的 Reboot → System 会先跑 /system/bin/rebootsystem.sh（见 twrp-functions.cpp
# tw_reboot() 的 rb_system 分支），然后再 setprop sys.powerctl reboot。
# 这里把 BCB 清掉，保证重启进的是 Android 而不是又回到 TWRP。
/system/bin/fix-bcb.sh
sync
exit 0
