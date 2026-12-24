#!/system/bin/sh
# TWRP 进入 fastbootd 模式（process_fastbootd_mode）时执行。
# 它运行在 startupArgs 读完 misc BCB 和 Clear_Bootloader_Message 之后，
# 所以在这里清理 misc + para 不会把刚读到的 --fastboot 抹掉，
# 同时清掉 para 里的残留标志，保证从 fastboot 重启进系统不会再被拉回 TWRP。
/system/bin/fix-bcb.sh
sync
exit 0
