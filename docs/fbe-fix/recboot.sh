#!/system/bin/sh
# 放到 recovery/root/system/bin/recboot.sh（配合 init.recovery.service.rc 使用）
# 顺序：logd -> logcat -> 等 hwservicemanager -> qseecom -> keymaster@4.1 / gatekeeper -> exec recovery
L=/tmp/recboot.log
log() { echo "$*" >>$L 2>/dev/null; }
DT=/diagtools
LIB=$DT/lib:/vendor/lib:/system/lib

log "== recboot start"

# 0) logd + logcat（TWRP 的 crypto 日志全走 libbase -> logd，ramdisk 里没有 logd 就什么都看不到）
if ! ps -A 2>/dev/null | grep -q logd; then
    LD_LIBRARY_PATH=$LIB $DT/bin/logd >>/tmp/logd.log 2>&1 &
    sleep 1
    LD_LIBRARY_PATH=$LIB $DT/bin/logcat -b all -G 4M >/dev/null 2>&1
    LD_LIBRARY_PATH=$LIB $DT/bin/logcat -b all -v threadtime -f /tmp/logcat.txt >>/tmp/logcat.err 2>&1 &
    log "logd/logcat up"
fi

# 1) 等 hwservicemanager 起来并稳定（keymaster 的注册全靠它）
i=0
while [ $i -lt 100 ]; do
    ps -A 2>/dev/null | grep -q hwservicemanager && break
    sleep 0.2
    i=$((i+1))
done
log "hwservicemanager wait=$i"
sleep 1

# 2) QSEE 通道
if ! ps -A 2>/dev/null | grep -q qseecomd; then
    /vendor/bin/qseecomd >>/tmp/qseecomd.log 2>&1 &
fi
sleep 1

# 3) keymaster / gatekeeper
if ! ps -A 2>/dev/null | grep -q keymaster@4.1; then
    LD_LIBRARY_PATH=/vendor/lib:/system/lib /vendor/bin/hw/android.hardware.keymaster@4.1-service-qti >>/tmp/km41.log 2>&1 &
fi
if ! ps -A 2>/dev/null | grep -q gatekeeper@1.0; then
    LD_LIBRARY_PATH=/vendor/lib:/system/lib /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti >>/tmp/gk10.log 2>&1 &
fi
sleep 3
ps -A 2>/dev/null | grep -e keymaster -e gatekeeper -e qseecom -e logd >>$L 2>&1
log "== exec recovery"

exec /system/bin/recovery
