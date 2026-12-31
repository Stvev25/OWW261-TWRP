#!/system/bin/sh
# OPlus SW5100 ColorOS Android 11 recovery bootstrap.
# TWRP 11's native fscrypt client talks HIDL Keymaster 4.1 + Gatekeeper 1.0.
# The stock vendor HALs need QSEECom and a live hwservicemanager for registration.
# Start them in dependency order, then exec the real TWRP binary as this PID.
LOG=/tmp/sw5100-tee.log
export LD_LIBRARY_PATH=/mnt/vendor_src/lib:/vendor/lib:/system/lib:/system/vendor/lib
log() { echo "$*" >> "$LOG" 2>&1; }
: > "$LOG"
log "bootstrap start (parallel service mode, pid $$)"
setprop twrp.sw5100.bootstrap running 2>/dev/null

# [OWW251] 我们的 init.recovery.qcom.rc on boot 只 chmod 了旧的几个二进制，
# dropuid / 4.0 HAL / lptools / resetprop 需要在这里补一次可执行位。
chmod 0755 /system/bin/sw5100-dropuid /system/bin/lptools /system/bin/resetprop 2>/dev/null
chmod 0755 /vendor/bin/hw/android.hardware.keymaster@4.0-service-qti 2>/dev/null
chmod 0755 /vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service 2>/dev/null
chmod 0755 /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti 2>/dev/null
chmod 0755 /vendor/bin/qseecomd 2>/dev/null

# SELinux permissive was requested in init.recovery.qcom.rc; reinforce it here.
echo 0 > /sys/fs/selinux/enforce 2>/dev/null

# hwservicemanager is auto-started by TWRP's system/etc/init/hwservicemanager.rc.
i=0
while [ "$(getprop hwservicemanager.ready)" != "true" ] && [ "$i" -lt 12 ]; do
    sleep 1
    i=$((i+1))
done
log "hwservicemanager.ready=$(getprop hwservicemanager.ready) after ${i}s"

# Device permissions (also set from init.recovery.qcom.rc on fs; repeat defensively).
chown system drmrpc /dev/qseecom 2>/dev/null
chmod 0660 /dev/qseecom 2>/dev/null
chown system system /dev/ion 2>/dev/null
chmod 0660 /dev/ion 2>/dev/null

bind_mount() {
    # $1=源 $2=目标；toybox mount 对 -o bind / --bind 支持不一致，两种都试
    mkdir -p "$2" 2>/dev/null
    mount --bind "$1" "$2" >> "$LOG" 2>&1 && return 0
    mount -o bind "$1" "$2" >> "$LOG" 2>&1 && return 0
    return 1
}

# [v13] /dev/block/bootdevice 就绪再起 qseecomd：qseecomd 的 RPMB 走 bootdevice，
# 早起来会 "rpmb: Error finding /dev/block/bootdevice"，之后 TEE 通讯全挂（keymaster -33）。
mkdir -p /dev/block/bootdevice 2>/dev/null
if [ ! -e /dev/block/bootdevice/by-name ] && [ -e /dev/block/by-name ]; then
    ln -sfn /dev/block/by-name /dev/block/bootdevice/by-name 2>/dev/null
    log "bootdevice: created /dev/block/bootdevice/by-name -> /dev/block/by-name"
fi
i=0
while [ ! -e /dev/block/bootdevice/by-name ] && [ "$i" -lt 50 ]; do
    sleep 0.2
    i=$((i+1))
done
log "bootdevice ready=$(test -e /dev/block/bootdevice/by-name && echo yes || echo no) after ${i}x0.2s"

# [v13] persist 要挂到 /mnt/vendor/persist：高通 Keymaster/Gatekeeper 的 TA 把安全数据
# 放在 /mnt/vendor/persist/data，TWRP 只把 persist 挂到 /persist，所以 qseecom-service
# 一直 restarting（TA 拿不到安全存储）。
mkdir -p /mnt/vendor/persist/data
if ! grep -q ' /mnt/vendor/persist ' /proc/mounts 2>/dev/null; then
    pok=0
    if grep -q ' /persist ' /proc/mounts 2>/dev/null; then
        bind_mount /persist /mnt/vendor/persist && pok=1
    fi
    if [ "$pok" = 0 ]; then
        for src in /dev/block/bootdevice/by-name/persist /dev/block/by-name/persist /dev/block/mmcblk0p7; do
            [ -e "$src" ] || continue
            if mount -t ext4 -o rw,nosuid,nodev "$src" /mnt/vendor/persist >> "$LOG" 2>&1; then
                pok=1
                break
            fi
        done
    fi
    if [ "$pok" = 0 ] && [ -d /persist ]; then
        # 最后兜底：bind 不被支持、persist 又被别处独占挂载时，用符号链接也够 TA 读写
        rmdir /mnt/vendor/persist 2>/dev/null
        ln -sfn /persist /mnt/vendor/persist 2>/dev/null && pok=2
    fi
    log "persist mount ok=$pok mnt=$(grep -c ' /mnt/vendor/persist ' /proc/mounts 2>/dev/null) link=$(test -L /mnt/vendor/persist && echo yes || echo no)"
fi
mkdir -p /mnt/vendor/persist/data 2>/dev/null
chown system system /mnt/vendor/persist/data 2>/dev/null
chmod 0770 /mnt/vendor/persist /mnt/vendor/persist/data 2>/dev/null

# qseecomd loads TEE apps from /firmware/image. Stock init.target.rc mounts
# modem at /vendor/firmware_mnt and init.qcom.rc symlinks /firmware to it.
# [v13] 改成真挂载点：/vendor 之后会被 TWRP 用真实 vendor 覆盖挂载，
# 那时 /vendor/firmware_mnt 会被盖掉，所以 /firmware 单独 bind 一份，不受影响。
mkdir -p /mnt/firmware_mnt
if ! grep -q ' /mnt/firmware_mnt ' /proc/mounts 2>/dev/null; then
    mount -t vfat -o ro,shortname=lower /dev/block/by-name/modem /mnt/firmware_mnt >> "$LOG" 2>&1 || log "WARN: firmware mount failed"
fi
mkdir -p /vendor/firmware_mnt /firmware
grep -q ' /vendor/firmware_mnt ' /proc/mounts 2>/dev/null || bind_mount /mnt/firmware_mnt /vendor/firmware_mnt
grep -q ' /firmware ' /proc/mounts 2>/dev/null || bind_mount /mnt/firmware_mnt /firmware
log "firmware mnt=$(grep -c ' /mnt/firmware_mnt ' /proc/mounts 2>/dev/null) fw=$(grep -c ' /firmware ' /proc/mounts 2>/dev/null) image=$(ls /firmware/image 2>/dev/null | wc -l)"

# [v13] fstab 自检：把动态分区那几行原样打进日志，直接证明第一列以 / 开头、
# 第三列是 /dev/block/mapper/<name>（v1/v2 格式的争议一眼可结）。
log "twrp.fstab: $(grep -E '^/(system_root|system_ext|vendor|product)[[:space:]]' /etc/twrp.fstab 2>/dev/null | tr '\n' '@')"

# [v13] fstab 自检：把动态分区那几行原样打进日志，直接证明第一列以 / 开头、

# TWRP kernel matches the stock OTA, but its ramdisk does not include the
# vendor_dlkm AWINIC haptic modules. Without them only the built-in PMIC
# qcom-hv-haptics node exists and /sys/class/leds/vibrator is absent, so TWRP's
# default vibrate() cannot drive the actual AW86927/AW8624 motor. Load the
# exact per-OTA signed stock modules before exec'ing recovery; wrong-chip
# module simply does not bind (ENODEV) and is harmless.
for m in haptic.ko aw8624.ko crc-itu-t.ko cyttsp5.ko cyttsp5_i2c.ko cyttsp5_device_access.ko cyttsp5_loader.ko pat9125.ko; do
    if [ -f "/vendor/lib/modules/$m" ]; then
        insmod "/vendor/lib/modules/$m" >> "$LOG" 2>&1 && log "loaded haptic module $m" || log "WARN: insmod $m failed"
    fi
done
log "vibrator LED present=$(test -e /sys/class/leds/vibrator/activate && echo yes || echo no)"

# P0: version-binding properties must come from this device's installed
# images, never from a release date hardcoded for another firmware.  Map the
# real super members only for this short read, then remove our dm nodes so
# TWRP's own Prepare_All_Super_Volumes() starts from the expected state.
prop_valid_date() {
    case "$1" in
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) return 0 ;;
        *) return 1 ;;
    esac
}
prop_from_file() {
    # Build props can contain a trailing CR and a value can be overridden later.
    awk -F= -v k="$2" '$1 == k { v=$2 } END { print v }' "$1" 2>/dev/null | tr -d '\r\n '
}
apply_project_identity() {
    # Confirmed retail project IDs take precedence over any
    # property text in the extracted overlay. Shared-pool or
    # unknown IDs fall back to the installed build_${PRJ}.prop.
    PRJ_MODEL=""
    PRJ_MARKET=""
    case "$PRJ" in
        21905) PRJ_MODEL=OWW212; PRJ_MARKET="OPPO Watch 3" ;;
        21907) PRJ_MODEL=OWW211; PRJ_MARKET="OPPO Watch 3 Pro" ;;
        22907) PRJ_MODEL=OWW221; PRJ_MARKET="OPPO Watch 4 Pro" ;;
        24909) PRJ_MODEL=OPWW234; PRJ_MARKET="OnePlus Watch 2" ;;
        24913) PRJ_MODEL=OWW242; PRJ_MARKET="OPPO Watch X2 Mini" ;;
        24908) PRJ_MODEL=OWW251; PRJ_MARKET="OPPO Watch X2" ;;
        24912) PRJ_MODEL=OPWW251; PRJ_MARKET="OnePlus Watch 3" ;;
        23912) PRJ_MODEL=OWW231; PRJ_MARKET="OPPO Watch X" ;;
        24915) PRJ_MODEL=OWW235; PRJ_MARKET="OPPO Watch Sport" ;;
        25901) PRJ_MODEL=OWW261; PRJ_MARKET="OPPO Watch X3" ;;
        25903) PRJ_MODEL=OWW263; PRJ_MARKET="OPPO Watch X3 Mini (eSIM)" ;;
        25907) PRJ_MODEL=OWW264; PRJ_MARKET="OPPO Watch X3 Mini (Bluetooth)" ;;
    esac
    if [ -n "$PRJ_MODEL" ]; then
        for k in ro.product.model ro.product.device ro.product.name \
            ro.product.vendor.model ro.product.vendor.device ro.product.vendor.name \
            ro.vendor.product.model ro.vendor.product.device ro.vendor.product.name \
            ro.vendor.product.oem ro.build.product; do
            resetprop "$k" "$PRJ_MODEL" >> "$LOG" 2>&1 || log "WARN: resetprop PRJ model failed: $k"
        done
        ID_NAME="$PRJ_MODEL"
        log "PRJ mapping prj=$PRJ model=$PRJ_MODEL market=$PRJ_MARKET"
    elif [ -n "$IDENTITY_FILE" ]; then
        ID_NAME="$(getprop ro.product.name)"
    else
        return 0
    fi
    [ -n "$ID_NAME" ] && resetprop ro.twrp.target.devices "$ID_NAME" >> "$LOG" 2>&1 || true
    # Marketing names are keyed by the actually installed model,
    # never by the binary donor.  Unknown/future codenames fall back
    # to the codename itself instead of borrowing another model's name.
    case "$ID_NAME" in
        OWW211) MARKET_NAME="OPPO Watch 3 Pro" ;;
        OWW212) MARKET_NAME="OPPO Watch 3" ;;
        OWW221) MARKET_NAME="OPPO Watch 4 Pro" ;;
        OWW231) MARKET_NAME="OPPO Watch X" ;;
        OPWW234) MARKET_NAME="OnePlus Watch 2" ;;
        OWW235) MARKET_NAME="OPPO Watch Sport" ;;
        OWW242) MARKET_NAME="OPPO Watch X2 Mini" ;;
        OPWW251) MARKET_NAME="OnePlus Watch 3" ;;
        OWW251) MARKET_NAME="OPPO Watch X2" ;;
        OWW261) MARKET_NAME="OPPO Watch X3" ;;
        OWW263) MARKET_NAME="OPPO Watch X3 Mini (eSIM)" ;;
        OWW264) MARKET_NAME="OPPO Watch X3 Mini (Bluetooth)" ;;
        *) MARKET_NAME="$ID_NAME" ;;
    esac
    [ -n "$PRJ_MARKET" ] && MARKET_NAME="$PRJ_MARKET"
    resetprop ro.product.market_name "$MARKET_NAME" >> "$LOG" 2>&1 || log "WARN: resetprop market name failed"
    # The shared About "Model" row displays the real hardware model, not the
    # internal build codename or donor device.
    resetprop twrp.device.model "$(getprop ro.product.model)" >> "$LOG" 2>&1 || log "WARN: resetprop display model failed"
    log "dynamic identity file=$IDENTITY_FILE model=$(getprop ro.product.model) device=$(getprop ro.product.device) brand=$(getprop ro.product.brand) manufacturer=$(getprop ro.product.manufacturer) name=$ID_NAME market_name=$MARKET_NAME"
}

SYS_PATCH=""
VEN_PATCH=""
IDENTITY_FILE=""
PRJ="$(getprop ro.boot.prjname)"
PROBE_SYS=/tmp/sw5100-super-system
PROBE_VEN=/tmp/sw5100-super-vendor
mkdir -p "$PROBE_SYS" "$PROBE_VEN"

# [v11] 不再用 lptools map/unmap 去抢 dm 设备。
# 真机反馈：TWRP 里只有 system 挂得上，vendor 永远挂不上。bootstrap 和 TWRP 是两个并行进程，
# 这里 "map -> mount -> probe -> unmap" 的窗口正好压在 TWRP 自己从 super 元数据建 dm 的时刻上：
# 谁先谁后都不确定，后到的一方只会拿到 "device already exists"，而 TWRP 不会重试，
# 那个分区在 Mount 页面里就永久挂不上。
# 现在只读、只等：dm 已存在就挂起来读属性，读完卸载，绝不 unmap（那是 TWRP 的 dm）；
# 只有 dm 一直没出现才自己 lptools map 一份，用完再 unmap。
dm_dev() {
    # $1=分区名 -> 打印对应的 /dev/block/dm-N（以 /sys/block/dm-*/dm/name 为准）
    for _d in /sys/block/dm-*/dm/name; do
        [ -r "$_d" ] || continue
        [ "$(cat "$_d" 2>/dev/null)" = "$1" ] || continue
        _x="${_d#/sys/block/}"
        echo "/dev/block/${_x%%/*}"
        return 0
    done
    return 1
}

wait_dm() {
    # $1=分区名，最多等 20s；找到就打印设备路径
    for _i in $(seq 1 100); do
        _dev="$(dm_dev "$1")" && { echo "$_dev"; return 0; }
        sleep 0.2
    done
    return 1
}

SYS_OWN=0
VEN_OWN=0

SYS_DEV="$(wait_dm system)"
if [ -z "$SYS_DEV" ] && [ -x /system/bin/lptools ] && /system/bin/lptools map system >> "$LOG" 2>&1; then
    SYS_DEV=/dev/block/mapper/system
    SYS_OWN=1
fi

if [ -n "$SYS_DEV" ]; then
    if mount -t ext4 -o ro,nodev,noexec "$SYS_DEV" "$PROBE_SYS" >> "$LOG" 2>&1; then
        for f in "$PROBE_SYS/system/build.prop" "$PROBE_SYS/build.prop"; do
            [ -r "$f" ] || continue
            v="$(prop_from_file "$f" ro.build.version.security_patch)"
            if prop_valid_date "$v"; then SYS_PATCH="$v"; log "dynamic system build.prop=$f platform_patch=$v"; break; fi
        done
        # OPPO stores the real retail identity in a project-selected overlay
        # next to the generic QTI build.prop, e.g. build_22907.prop.
        if [ -n "$PRJ" ] && [ -r "$PROBE_SYS/system/build_${PRJ}.prop" ]; then
            IDENTITY_FILE="$PROBE_SYS/system/build_${PRJ}.prop"
            for k in ro.product.model ro.product.device ro.product.name ro.product.brand ro.product.manufacturer \
                ro.build.product ro.build.fingerprint ro.vendor.build.fingerprint \
                ro.product.vendor.model ro.product.vendor.device ro.product.vendor.name ro.product.vendor.brand ro.product.vendor.manufacturer \
                ro.vendor.product.model ro.vendor.product.device ro.vendor.product.name ro.vendor.product.brand ro.vendor.product.oem \
                ro.product.system.manufacturer ro.product.product.manufacturer ro.product.system_ext.manufacturer ro.product.odm.manufacturer; do
                v="$(prop_from_file "$IDENTITY_FILE" "$k")"
                if [ -n "$v" ] && [ -x /system/bin/resetprop ]; then
                    resetprop "$k" "$v" >> "$LOG" 2>&1 || log "WARN: resetprop identity failed: $k"
                fi
            done
        else
            log "WARN: project identity build_${PRJ}.prop unavailable; trying PRJ fallback"
        fi
        umount "$PROBE_SYS" >> "$LOG" 2>&1 || log "WARN: could not unmount temporary system"
    else
        log "WARN: temporary read-only system mount failed dev=$SYS_DEV"
    fi
else
    log "WARN: system dm missing; dynamic platform patch unavailable"
fi
if [ "$SYS_OWN" = 1 ]; then
    /system/bin/lptools unmap system >> "$LOG" 2>&1 || log "WARN: lptools unmap system failed"
fi

VEN_DEV="$(wait_dm vendor)"
if [ -z "$VEN_DEV" ] && [ -x /system/bin/lptools ] && /system/bin/lptools map vendor >> "$LOG" 2>&1; then
    VEN_DEV=/dev/block/mapper/vendor
    VEN_OWN=1
fi

if [ -n "$VEN_DEV" ]; then
    if mount -t ext4 -o ro,nodev,noexec "$VEN_DEV" "$PROBE_VEN" >> "$LOG" 2>&1; then
        for f in "$PROBE_VEN/etc/build.prop" "$PROBE_VEN/build.prop"; do
            [ -r "$f" ] || continue
            v="$(prop_from_file "$f" ro.vendor.build.security_patch)"
            if prop_valid_date "$v"; then VEN_PATCH="$v"; log "dynamic vendor build.prop=$f vendor_patch=$v"; break; fi
        done
        umount "$PROBE_VEN" >> "$LOG" 2>&1 || log "WARN: could not unmount temporary vendor"
    else
        log "WARN: temporary read-only vendor mount failed dev=$VEN_DEV"
    fi
else
    log "WARN: vendor dm missing; dynamic vendor patch unavailable"
fi
if [ "$VEN_OWN" = 1 ]; then
    /system/bin/lptools unmap vendor >> "$LOG" 2>&1 || log "WARN: lptools unmap vendor failed"
fi

# 真机上 ro.vendor.build.security_patch 可能是空串（231 v10 日志就是空），
# 空串会让 keymaster 的版本绑定直接失效。拿不到 vendor 的真值就退回 platform patch。
if ! prop_valid_date "$VEN_PATCH"; then
    if prop_valid_date "$SYS_PATCH"; then
        VEN_PATCH="$SYS_PATCH"
        log "vendor patch unavailable; fallback to platform patch $VEN_PATCH"
    fi
fi

rmdir "$PROBE_SYS" "$PROBE_VEN" 2>/dev/null || true
if [ -x /system/bin/resetprop ]; then
    apply_project_identity
    if prop_valid_date "$SYS_PATCH"; then
        resetprop ro.build.version.security_patch "$SYS_PATCH" >> "$LOG" 2>&1 && log "version binding platform_patch=$SYS_PATCH (dynamic)" || log "WARN: resetprop platform patch failed"
        resetprop twrp.security_patch "$SYS_PATCH" >> "$LOG" 2>&1 || log "WARN: resetprop display security patch failed"
    else
        log "WARN: dynamic platform patch unavailable; keeping build default $(getprop ro.build.version.security_patch)"
    fi
    if prop_valid_date "$VEN_PATCH"; then
        resetprop ro.vendor.build.security_patch "$VEN_PATCH" >> "$LOG" 2>&1 && log "version binding vendor_patch=$VEN_PATCH (dynamic)" || log "WARN: resetprop vendor patch failed"
    else
        log "WARN: dynamic vendor patch unavailable; keeping build default $(getprop ro.vendor.build.security_patch)"
    fi
else
    log "WARN: resetprop absent; cannot update read-only version binding"
fi

# ColorOS Watch V3 uses its own stock TEE userspace set.  V4/V5 share the
# OWW261 default vendor tree already baked into this unified ramdisk.  Copy
# the minimal increment over the in-memory vendor view before starting TEE.
V3_TEE=0
case "$(getprop ro.boot.prjname)" in
    21905|21907) V3_TEE=1 ;;
esac
case "$(getprop ro.boot.dtbo_idx)" in
    13|14|15) V3_TEE=1 ;;
esac
if [ "$V3_TEE" = 1 ] && [ -d /vendor/tee-v3 ]; then
    if cp -a /vendor/tee-v3/. /vendor/ >> "$LOG" 2>&1; then
        chmod 0755 /vendor/bin/qseecomd /vendor/bin/hw/* 2>/dev/null
        log "TEE userspace pool=V3 increment applied"
    else
        log "WARN: V3 TEE increment copy failed"
    fi
else
    log "TEE userspace pool=V4/V5 default (v3_detected=$V3_TEE)"
fi

# 1. QSEECom daemon, then its HIDL wrapper.
if ! ps -A 2>/dev/null | grep -q qseecomd; then
    /vendor/bin/qseecomd >> "$LOG" 2>&1 &
fi
sleep 1
# The stock HIDL QSEECom wrapper can exit if started before qseecomd is
# ready. Keep retrying with a liveness check; normal ColorOS has this service
# resident alongside Keymaster/Gatekeeper.
for qtry in 1 2 3 4 5; do
    if ps -A 2>/dev/null | grep -q '[v]endor.qti.hardware.qseecom@'; then
        log "QSEECom HIDL wrapper alive at attempt $qtry"
        break
    fi
    log "starting QSEECom HIDL wrapper attempt $qtry"
    /system/bin/sw5100-dropuid 1000 1000 1026 /vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service >> "$LOG" 2>&1 &
    sleep 1
done
if ! ps -A 2>/dev/null | grep -q '[v]endor.qti.hardware.qseecom@'; then
    log "WARN: QSEECom HIDL wrapper not resident after retries"
fi

# 2. Keymaster 4.1 and Gatekeeper 1.0 (stock QTI binaries, 32-bit).
# Start the stock vendor @4.0 service. Unmodified TWRP 11 natively enumerates
# @4.0; do NOT replace this with @4.1 alone or it cannot find Keymaster without
# a source patch. @4.0 is the same QTI HAL/TA path used for FBE unwrap.
if ! ps -A 2>/dev/null | grep -q 'keymaster@4.0-service-qti'; then
    # stock init: user system, group system drmrpc
    /system/bin/sw5100-dropuid 1000 1000 1026 /vendor/bin/hw/android.hardware.keymaster@4.0-service-qti >> "$LOG" 2>&1 &
fi
if ! ps -A 2>/dev/null | grep -q 'gatekeeper@1.0-service-qti'; then
    # stock init: user system, group system
    /system/bin/sw5100-dropuid 1000 1000 0 /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti >> "$LOG" 2>&1 &
fi
sleep 2
log "--- processes ---"
ps -A 2>/dev/null | grep -E 'hwservicemanager|qseecom|keymaster|gatekeeper|vndservicemanager' >> "$LOG" 2>&1

# The embedded Watch Reader selects rect/round resources from the real
# framebuffer.  No external /twres profile copy is needed or attempted here.

# The About page reads this non-persistent property. Never block recovery on it.
if IFS= read -r kernel_release < /proc/sys/kernel/osrelease && [ -n "$kernel_release" ]; then
    setprop twrp.kernel.release "$kernel_release" || log "kernel display property unavailable"
fi
log "bootstrap exec recovery"
# TWRP's Data Media setup records /sdcard as the symlink target but on this
# pure-FBE device does not bind it after decryption.  Wait in the background
# for the real CE-unlocked user storage, then expose it to the ZIP picker and
# other standard /sdcard users.  Never blocks the recovery UI.
(
    i=0
    while [ "$i" -lt 300 ]; do
        if [ "$(getprop twrp.decrypt.done)" = "true" ] && [ -d /data/media/0 ]; then
            if ! grep -q ' /sdcard ' /proc/mounts 2>/dev/null; then
                if mount --bind /data/media/0 /sdcard >> "$LOG" 2>&1; then
                    log "storage: bound decrypted /data/media/0 to /sdcard"
                else
                    log "WARN: storage: /sdcard bind failed"
                fi
            fi
            break
        fi
        i=$((i + 1))
        sleep 1
    done
) &
log "bootstrap done (service mode) — recovery 早已由 init 独立启动，这里不再 exec"
setprop twrp.sw5100.bootstrap done 2>/dev/null
exit 0

