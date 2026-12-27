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

# 不在 log-saver 里强推 sys.usb.config：setprop 成相同值不会触发属性事件，
# 而在切换过程中强推又会把 fastboot/adb 顶掉。只记录状态用于诊断。

# 兜底拉起 crypto HAL（幂等：已在跑则不重复启动）
ensure_crypto_hals() {
    [ -e /dev/qseecom ] || return 0
    chown system drmrpc /dev/qseecom 2>/dev/null
    chmod 0660 /dev/qseecom 2>/dev/null
    chown system system /dev/ion 2>/dev/null
    chmod 0660 /dev/ion 2>/dev/null
    chmod 0755 /vendor/bin/qseecomd /vendor/bin/hw/* 2>/dev/null
    if ! pidof qseecomd >/dev/null 2>&1 && [ -x /vendor/bin/qseecomd ]; then
        /system/bin/sh /system/bin/start-hal.sh /tmp/qseecomd.log /vendor/bin/qseecomd &
        sleep 1
    fi
    if ! pidof vendor.qti.hardware.qseecom@1.0-service >/dev/null 2>&1 && [ -x /vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service ]; then
        /system/bin/sh /system/bin/start-hal.sh /tmp/qseecom-service.log /vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service &
        sleep 1
    fi
    if ! pidof android.hardware.keymaster@4.1-service-qti >/dev/null 2>&1 && [ -x /vendor/bin/hw/android.hardware.keymaster@4.1-service-qti ]; then
        /system/bin/sh /system/bin/start-keymaster.sh &
    fi
    if ! pidof android.hardware.gatekeeper@1.0-service-qti >/dev/null 2>&1 && [ -x /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti ]; then
        /system/bin/sh /system/bin/start-hal.sh /tmp/gatekeeper.log /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti &
    fi
}

ensure_crypto_hals

# 环境快照：解密实验每一轮都要看的几项（崩溃循环时这些就是全部线索）
diag() {
    OUT_F="$OUT/twrp-diag.txt"
    {
        echo "--- date ---"; date
        echo "--- selinux ---"; cat /sys/fs/selinux/enforce 2>&1; getenforce 2>&1
        echo "--- props ---"; getprop 2>/dev/null | grep -Ei "crypto|keymaster|gatekeeper|init.svc|vintf|usb\.state|usb\.config|usb\.ffs|usb\.controller|ro\.boot\.usb|ro\.debuggable"
        echo "--- UDC ---"; cat /config/usb_gadget/g1/UDC 2>&1; ls -l /config/usb_gadget/g1/configs/b.1/ 2>&1
        echo "--- ffs svc ---"; for s in adbd fastbootd recovery; do echo "  init.svc.$s = $(getprop init.svc.$s)"; done
        echo "--- 服务状态 ---"
        for s in hwservicemanager servicemanager vndservicemanager \
                 vendor.qseecomd qseecom-service vendor.keymaster-4-1 gatekeeper-1-0 \
                 keystore keystore_auth; do
            echo "  $s = $(getprop init.svc.$s)"
        done
        echo "--- ps ---"; ps 2>/dev/null | grep -Ei "hwservice|qseecom|keymaster|gatekeeper|keystore" 
        echo "--- nodes ---"; ls -l /dev/qseecom /dev/ion /dev/binder /dev/hwbinder /dev/vndbinder 2>&1
        echo "--- misc/keystore ---"; ls -l /tmp/misc /tmp/misc/keystore 2>&1
        echo "--- vintf ---"; ls -l /vendor/etc/vintf/manifest.xml /system/etc/vintf/manifest.xml 2>&1
        echo "--- recovery.fstab ---"; cat /system/etc/recovery.fstab 2>&1
        echo "--- ramdisk libs ---"; ls -l /system/lib/*keymaster* /system/lib/*gatekeeper* /vendor/lib/*keymaster* 2>&1
        echo "--- 崩溃计数 (Starting TWRP 行数，>1 就是在重启循环) ---"
        grep -c "Starting TWRP" /tmp/recovery.log 2>/dev/null
        echo "--- misc BCB 前 32 字节（全是 0 才对；有 boot-recovery 就会一直进 recovery）---"
        for d in /dev/block/bootdevice/by-name/misc /dev/block/by-name/misc \
                 /dev/block/bootdevice/by-name/para /dev/block/by-name/para; do
            [ -e "$d" ] || continue
            echo "  $d"
            dd if="$d" bs=32 count=1 2>/dev/null | od -An -tx1 2>/dev/null | tr -s ' \n' ' '
            echo ""
        done
        echo "--- by-name 分区列表 ---"
        ls /dev/block/bootdevice/by-name 2>&1 | tr '\n' ' '
        echo ""
        echo "--- dmesg: qseecom/keymaster/binder ---"
        dmesg 2>/dev/null | grep -iE "qseecom|keymaster|binder|ion" | tail -20
    } > "$OUT_F" 2>&1
    chmod 0644 "$OUT_F" 2>/dev/null
}

diag

BEAT=0
while true; do
    dmesg > $OUT/twrp-dmesg.log 2>/dev/null
    [ -f /tmp/recovery.log ] && cp -f /tmp/recovery.log $OUT/twrp-recovery.log 2>/dev/null
    [ -f /tmp/twrp.log ] && cp -f /tmp/twrp.log $OUT/twrp-twrp.log 2>/dev/null
    # crypto HAL 的 stdout/stderr（start-hal.sh / start-keymaster.sh 落的）
    for f in /tmp/qseecomd.log /tmp/qseecom-service.log /tmp/km41.log /tmp/gatekeeper.log; do
        [ -f "$f" ] && cp -f "$f" "$OUT/twrp-hal-$(basename $f)" 2>/dev/null
    done
    chmod 0644 $OUT/twrp-hal-*.log 2>/dev/null
    # 每 10 轮（约 30 秒）刷新一次环境快照，抓崩溃前的最后状态
    BEAT=$((BEAT + 1))
    [ $((BEAT % 10)) -eq 0 ] && diag
    chmod 0644 $OUT/twrp-*.log 2>/dev/null
    echo "$(date) mounted=$LOGDIR_OK state=$(getprop sys.usb.state) size=$(wc -c < /tmp/recovery.log 2>/dev/null)" \
        >> $OUT/twrp-beat.log 2>/dev/null
    chmod 0644 $OUT/twrp-beat.log 2>/dev/null
    sleep 3
done
