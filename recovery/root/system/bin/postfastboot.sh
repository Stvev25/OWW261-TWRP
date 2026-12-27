#!/system/bin/sh
# TWRP 进入 fastbootd 模式（process_fastbootd_mode）时执行。
# 它运行在 startupArgs 读完 misc BCB 和 Clear_Bootloader_Message 之后，
# 所以在这里清理 misc + para 不会把刚读到的 --fastboot 抹掉，
# 同时清掉 para 里的残留标志，保证从 fastboot 重启进系统不会再被拉回 TWRP。
/system/bin/fix-bcb.sh

# watch_mdpi 主题缺少 fastboot 页面时，主动把 USB 切到 fastboot（先 none 清 ffs.ready，
# 再由 TWRP 自带 init.rc 的 configfs 触发器启动 fastbootd 并绑定 ffs.fastboot）
setprop sys.usb.config none
sleep 1
setprop sys.usb.configfs 1
setprop sys.usb.config fastboot

sync
exit 0
