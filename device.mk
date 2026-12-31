#
# OPPO Watch X3 (OWW261) device config
#
# recovery/root/** 由 TARGET_RECOVERY_DEVICE_DIRS 自动拷进 recovery ramdisk：
#   recovery/root/system/etc/{recovery,twrp}.fstab   mount / fastbootd 用
#   recovery/root/init.recovery.qcom*.rc             建 /dev/block 链接、UDC 名兜底
#   recovery/root/system/bin/rebootedl.sh            EDL 兜底脚本
#   recovery/root/system/bin/install-twrp.sh         覆盖官方 recovery
#

LOCAL_PATH := device/oppo/OWW261

# TWRP 认设备名用，避免刷入时提示不匹配
PRODUCT_PROPERTY_OVERRIDES += \
    ro.twrp.target.devices=OWW261

# ---------------------------------------------------------------------------
# MCU 速查脚本：文件放在设备树 system/bin/，构建时拷进 recovery ramdisk 的
# /system/bin，刷完机在 TWRP Terminal 里直接敲 mcuupdater_help 看用法。
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/system/bin/mcuupdater_help:$(TARGET_COPY_OUT_RECOVERY)/root/system/bin/mcuupdater_help

# ---------------------------------------------------------------------------
# crypto blobs（从本机 /vendor、/system 提取，32 位）
# 关键：keymaster@4.1-service-qti 硬依赖 android.hardware.keymaster@3.0.so，
# 缺这个会 CANNOT LINK，解密永远失败。必须把 system/lib 下的几个 keymaster
# /gatekeeper /libion 一起拷进 recovery ramdisk。
#
# 2026-12-27：恢复 FBE 解密所需 crypto HAL 与库。
# 5 个 system/lib/*.so（含 keymaster@3.0.so，被 @4.0/@4.1 DT_NEEDED 硬依赖）
# 统一复制到 /vendor/lib/，避免与 TWRP 构建产物在 /system/lib/ 冲突（overriding commands）。
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilt/vendor/etc/vintf/manifest.xml:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/vintf/manifest.xml \
    $(LOCAL_PATH)/prebuilt/vendor/bin/qseecomd:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/qseecomd \
    $(LOCAL_PATH)/prebuilt/vendor/bin/hw/android.hardware.keymaster@4.1-service-qti:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/hw/android.hardware.keymaster@4.1-service-qti \
    $(LOCAL_PATH)/prebuilt/vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti \
    $(LOCAL_PATH)/prebuilt/vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/hw/vendor.qti.hardware.qseecom@1.0-service \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libQSEEComAPI.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libQSEEComAPI.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libqtikeymaster4.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libqtikeymaster4.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libkeymasterutils.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libkeymasterutils.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libkeymasterdeviceutils.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libkeymasterdeviceutils.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libkeymasterprovision.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libkeymasterprovision.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libqcbor.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libqcbor.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libdrmfs.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libdrmfs.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libQBTA_handler.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libQBTA_handler.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/vendor.qti.hardware.qseecom@1.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/vendor.qti.hardware.qseecom@1.0.so \
    $(LOCAL_PATH)/prebuilt/vendor/etc/init/qseecomd.rc:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/init/qseecomd.rc \
    $(LOCAL_PATH)/prebuilt/vendor/etc/init/android.hardware.keymaster@4.1-service-qti.rc:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/init/android.hardware.keymaster@4.1-service-qti.rc \
    $(LOCAL_PATH)/prebuilt/vendor/etc/init/android.hardware.gatekeeper@1.0-service-qti.rc:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/init/android.hardware.gatekeeper@1.0-service-qti.rc \
    $(LOCAL_PATH)/prebuilt/vendor/etc/init/vendor.qti.hardware.qseecom@1.0-service.rc:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/init/vendor.qti.hardware.qseecom@1.0-service.rc \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.keymaster@3.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.keymaster@3.0.so \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.keymaster@4.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.keymaster@4.0.so \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.keymaster@4.1.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.keymaster@4.1.so \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.gatekeeper@1.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.gatekeeper@1.0.so \
    $(LOCAL_PATH)/prebuilt/system/lib/libion.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libion.so \
    $(LOCAL_PATH)/prebuilt/system/lib/libresetprop.so:$(TARGET_COPY_OUT_RECOVERY)/root/system/lib/libresetprop.so

# ---- 2026-12-28：对齐一台已验证「能解密 / 能跑 fastbootd」的同平台 recovery（sw5100）----
# 它比我们多打包了 5 个 QTI 库 + gatekeeper impl + keymaster@4.0 的 HAL 二进制；
# 这些是 qseecom-service 在瘦身 vendor 下退出 1、以及 keymaster 只能走 4.1 的直接原因。
# 只做追加，原有用 4.1 的那套拷贝规则一行未动。
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilt/vendor/bin/hw/android.hardware.keymaster@4.0-service-qti:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/bin/hw/android.hardware.keymaster@4.0-service-qti \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libdrmtime.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libdrmtime.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libqisl.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libqisl.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/librpmb.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/librpmb.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libssd.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libssd.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libtime_genoff.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libtime_genoff.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/libdiag.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libdiag.so \
    $(LOCAL_PATH)/prebuilt/vendor/lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/hw/android.hardware.gatekeeper@1.0-impl-qti.so
