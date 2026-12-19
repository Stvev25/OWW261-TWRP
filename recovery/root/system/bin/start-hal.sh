#!/system/bin/sh
# 通用 HAL 启动壳：把 stdout/stderr 落到日志再 exec，进程号不丢（ctl.stop 仍能杀到）
# 用法: start-hal.sh <日志文件> <可执行文件> [参数...]
LOG="$1"; BIN="$2"; shift 2
exec >>"$LOG" 2>&1
echo "=== start $BIN $(date) ==="
exec "$BIN" "$@"
