#!/system/bin/sh
# TWRP 自救日志：把恢复程序的 log / dmesg 落到 userdata 分区
#
# 为什么需要它：这台机刷进去的 TWRP 里 adb 起不来（USB gadget 没绑上），
# recovery.log 只在 ramdisk 的 /tmp 里，一重启就没了；Android 侧 shell 用户
# 又读不到 /cache/recovery 和 /sys/fs/pstore，等于拿不到任何线索。
#
# 做法：把 userdata 分区（FBE 未解密也能挂，只是文件名加密）单独挂到
# /mnt/logdata，不碰 TWRP 自己的 /data 挂载状态，然后把 log 每 3 秒刷一次。
# 重启进 Android 后（adb shell su 可用）：
#     su -c 'cat /data/local/tmp/twrp-recovery.log' > twrp.log
# 就能看到 TWRP 那一次启动到底死在哪。

DATA_DEV=/dev/block/bootdevice/by-name/userdata
MNT=/mnt/logdata
OUT=$MNT/local/tmp

mkdir -p $MNT

# 等 userdata 节点就绪（by-name 链接在 on fs 之后才建好）
i=0
while [ $i -lt 30 ]; do
    [ -e $DATA_DEV ] && break
    i=$((i + 1))
    sleep 1
done

# 挂到独立挂载点，失败时两种文件系统都试一遍
i=0
while [ $i -lt 30 ]; do
    mount | grep -q " $MNT " && break
    mount -t f2fs -o rw $DATA_DEV $MNT 2>/dev/null || \
        mount -t ext4 -o rw $DATA_DEV $MNT 2>/dev/null
    mount | grep -q " $MNT " && break
    i=$((i + 1))
    sleep 1
done

if mount | grep -q " $MNT "; then
    mkdir -p $OUT 2>/dev/null
    chmod 0777 $OUT 2>/dev/null
    LOGDIR_OK=1
else
    # 挂不上就退回 /tmp，至少 TWRP 里 adb 一旦能用还能看到
    OUT=/tmp
    LOGDIR_OK=0
fi

# USB 兜底：TWRP 自己没把 sys.usb.config 设起来时，硬推一次 adb
# （UDC 名已确认是 4e00000.dwc3，写在 init.recovery.qcom.rc 的 on init 里）
sleep 20
if [ -z "$(getprop sys.usb.state)" ] || [ "$(getprop sys.usb.state)" = "none" ]; then
    setprop sys.usb.configfs 1
    setprop sys.usb.config adb
fi

while true; do
    dmesg > $OUT/twrp-dmesg.log 2>/dev/null
    [ -f /tmp/recovery.log ] && cp -f /tmp/recovery.log $OUT/twrp-recovery.log 2>/dev/null
    [ -f /tmp/twrp.log ] && cp -f /tmp/twrp.log $OUT/twrp-twrp.log 2>/dev/null
    chmod 0644 $OUT/twrp-*.log 2>/dev/null
    echo "$(date) mounted=$LOGDIR_OK state=$(getprop sys.usb.state) size=$(wc -c < /tmp/recovery.log 2>/dev/null)" \
        >> $OUT/twrp-beat.log 2>/dev/null
    chmod 0644 $OUT/twrp-beat.log 2>/dev/null
    sleep 3
done
