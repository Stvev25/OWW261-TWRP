#!/system/bin/sh
# postrecoveryboot.sh - TWRP 启动后执行：阻止原厂 OTA 在下次开机把 recovery 恢复成原厂
# 机制：A.319 的 /vendor/bin/install-recovery.sh 会用 /vendor/recovery-from-boot.p
#       把 recovery 还原（vendor_flash_recovery 服务，开机执行）。
# 本脚本尝试删掉这些文件（/system 与 /vendor 可能只读，失败不致命）。
# 若 /vendor 是只读（shared_blocks），真正有效的保护是：OTA 之后保持 boot 被修改
# （例如刷 Magisk），applypatch 的 boot 源哈希不匹配就会失败，recovery 不会被覆盖。

mount -o rw,remount /vendor 2>/dev/null
mount -o rw,remount /system 2>/dev/null
rm -f /vendor/recovery-from-boot.p
rm -f /vendor/bin/install-recovery.sh
rm -f /vendor/etc/init/vendor_flash_recovery.rc
rm -f /system/recovery-from-boot.p
rm -f /system/bin/install-recovery.sh
rm -f /system/etc/install-recovery.sh
# TWRP 此刻已在 startupArgs 中读完 misc BCB，可以安全清理 misc + para，
# 防止下次重启（含 adb reboot 直接重启进系统）被旧 boot-recovery 拉回 TWRP。
/system/bin/fix-bcb.sh
sync
exit 0
