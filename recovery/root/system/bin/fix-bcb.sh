#!/system/bin/sh
# 清掉 misc（或 para）分区开头的 bootloader control block
#
# 「Reboot → System 之后又自己进 TWRP」最常见的原因就是这里还留着
# boot-recovery 命令：ABL 每次开机读到 misc 里的 boot-recovery 就进 recovery，
# 而 recovery 里如果没把它清掉，就永远出不去。
#
# TWRP 自己启动时会调 clear_bootloader_message()（依赖 /etc/recovery.fstab 里的
# /misc 条目）；本机不一定在 fstab 里命中，所以这里直接按块设备兜底清一遍，
# 并且把清之前/之后的前 32 字节打进 /tmp/reboot-fix.log 方便判断。

LOG=/tmp/reboot-fix.log
say() { echo "$@"; echo "$@" >>"$LOG"; }

hex32() {
    # 打印前 32 字节；没有 od 就返回空
    command -v od >/dev/null 2>&1 || return 0
    dd if="$1" bs=32 count=1 2>/dev/null | od -An -tx1 | tr -s ' \n' ' '
}

CLEARED=0
for dev in /dev/block/bootdevice/by-name/misc \
           /dev/block/by-name/misc \
           /dev/block/bootdevice/by-name/para \
           /dev/block/by-name/para ; do
    [ -e "$dev" ] || continue
    say "== $dev"
    say "   before: $(hex32 "$dev")"
    if dd if=/dev/zero of="$dev" bs=2048 count=1 conv=fsync 2>>"$LOG"; then
        say "   cleared 2048 bytes"
        CLEARED=1
    else
        say "   !! clear FAILED（分区只读？）"
    fi
    say "   after : $(hex32 "$dev")"
done

if [ "$CLEARED" = "0" ]; then
    say "!! 没找到 misc/para 节点，列出 by-name 供排查："
    ls /dev/block/bootdevice/by-name /dev/block/by-name 2>&1 | tr '\n' ' ' >>"$LOG"
    say ""
fi

sync
[ "$CLEARED" = "1" ]
