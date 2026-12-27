#!/system/bin/sh
# keymaster@4.1 启动器（OWW261 / OPPO Watch (OWW261)）
#
# 为什么要等：这个 HAL 初始化时要通过 qseecom 跟 TEE 握手，qseecomd 与
# qseecom-service 没起来就直接 init 会失败，然后 hwservicemanager 里就没有
# keymaster 实例 —— TWRP 那边表现为每秒重试、屏幕闪。
#
# 日志落 /tmp/km41.log，由 twrp-log-saver 带回 userdata 取证。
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

# 给 TEE 一点时间把 listener 注册上，再拉 keymaster
sleep 2
echo "--- exec keymaster@4.1-service-qti ---"
exec /vendor/bin/hw/android.hardware.keymaster@4.1-service-qti
