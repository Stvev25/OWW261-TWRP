#!/system/bin/sh
#
# 用当前正在运行的 TWRP 覆盖官方 recovery 分区
# 在 TWRP 终端执行：install-twrp.sh
# 或指定镜像：install-twrp.sh /path/to/recovery.img
#
# 原理：把 recovery.img 直接 dd 到 /dev/block/bootdevice/by-name/recovery
# （分区已在 twrp.fstab 里标了 flashimg=1，也可在 Install → Install Image 里选）
#

set -e

RECOVERY_BLK="/dev/block/bootdevice/by-name/recovery"
# 备用路径（本机实为 eMMC，按 by-name -> bootdevice -> 常见控制器顺序探测）
for cand in /dev/block/by-name/recovery /dev/block/platform/soc/*/by-name/recovery; do
    if [ ! -e "$RECOVERY_BLK" ] && [ -e "$cand" ]; then
        RECOVERY_BLK="$cand"
        break
    fi
done

if [ ! -e "$RECOVERY_BLK" ]; then
    echo "错误：找不到 recovery 分区节点"
    echo "请先确认 /dev/block/by-name 或 bootdevice 已创建"
    ls -l /dev/block/bootdevice/by-name/ 2>/dev/null || true
    ls -l /dev/block/by-name/ 2>/dev/null || true
    exit 1
fi

IMG="$1"
if [ -z "$IMG" ]; then
    # 未指定镜像时，尝试常见位置
    for p in /tmp/recovery.img /sdcard/recovery.img /cache/recovery.img /data/recovery.img; do
        if [ -f "$p" ]; then
            IMG="$p"
            break
        fi
    done
fi

if [ -z "$IMG" ] || [ ! -f "$IMG" ]; then
    echo "用法："
    echo "  1) 先把 recovery.img 放到 /tmp 或 /sdcard："
    echo "       adb push recovery.img /tmp/"
    echo "  2) 在 TWRP 终端执行："
    echo "       install-twrp.sh"
    echo "     或指定路径："
    echo "       install-twrp.sh /tmp/recovery.img"
    echo ""
    echo "也可在 TWRP 图形界面："
    echo "  Install → Install Image → 选 recovery.img → 选 Recovery 分区 → 滑动刷入"
    exit 1
fi

SIZE=$(wc -c < "$IMG" 2>/dev/null || echo 0)
if [ "$SIZE" -lt 1000000 ]; then
    echo "错误：镜像太小（$SIZE 字节），可能不是有效的 recovery.img"
    exit 1
fi

echo "准备覆盖官方 recovery"
echo "  镜像: $IMG ($SIZE 字节)"
echo "  目标: $RECOVERY_BLK"
echo ""
echo "3 秒后开始写入，可 Ctrl+C 取消..."
sleep 3

# 关闭分区写保护（部分机型）
echo 0 > /sys/block/$(basename $(readlink -f $RECOVERY_BLK 2>/dev/null || echo $RECOVERY_BLK))/force_ro 2>/dev/null || true

dd if="$IMG" of="$RECOVERY_BLK" bs=4096 conv=fsync
sync
sync

echo ""
echo "写入完成。请重启到 recovery 验证："
echo "  reboot recovery"
echo "或："
echo "  adb reboot recovery"
echo ""
echo "回滚官方 recovery：用 OFP/官方包里的 recovery.img 同样执行本脚本即可。"
