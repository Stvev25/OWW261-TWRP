#!/system/bin/sh
# keymaster@4.1 启动器（OWW251 / OPPO Watch X2）
# 日志落 /tmp/km41.log，便于取证。
LOG=/tmp/km41.log
exec >>"$LOG" 2>&1

echo "=== keymaster launcher: $(date) ==="

n=0
while [ ! -e /dev/qseecom ] && [ $n -lt 40 ]; do
    n=$((n + 1))
    sleep 1
done
echo "qseecom node: $(ls -l /dev/qseecom 2>&1)"

# 兼容 init 启动和 shell 启动两种方式：同时检查 init.svc 和 pidof
n=0
while [ "$(getprop init.svc.qseecom-service)" != "running" ] && \
      ! pidof vendor.qti.hardware.qseecom@1.0-service >/dev/null 2>&1 && \
      [ $n -lt 10 ]; do
    n=$((n + 1))
    sleep 1
done
echo "init.svc.qseecom-service=$(getprop init.svc.qseecom-service)"
echo "init.svc.vendor.qseecomd=$(getprop init.svc.vendor.qseecomd)"
echo "pid qseecom-service=$(pidof vendor.qti.hardware.qseecom@1.0-service 2>/dev/null)"
echo "pid qseecomd=$(pidof qseecomd 2>/dev/null)"

sleep 2
echo "--- exec keymaster@4.1-service-qti ---"
exec /vendor/bin/hw/android.hardware.keymaster@4.1-service-qti
