#
# OPPO Watch (OWW261) device config
#
# recovery/root/** 由 TARGET_RECOVERY_DEVICE_DIRS 自动拷进 recovery ramdisk：
#   recovery/root/system/etc/{recovery,twrp}.fstab   mount / fastbootd 用
#   recovery/root/init.recovery.qcom*.rc             建 /dev/block 链接、UDC 名兜底
#   recovery/root/system/bin/rebootedl.sh            EDL 兜底脚本
#

LOCAL_PATH := device/oppo/OWW261

# TWRP 认设备名用，避免刷入时提示不匹配
PRODUCT_PROPERTY_OVERRIDES += \
    ro.twrp.target.devices=OWW261

# ---------------------------------------------------------------------------
# crypto blobs（从本机 /vendor、/system 提取，32 位）
# 关键：keymaster@4.1-service-qti 硬依赖 android.hardware.keymaster@3.0.so，
# 缺这个会 CANNOT LINK，解密永远失败。必须把 system/lib 下的几个 keymaster
# /gatekeeper /libion 一起拷进 recovery ramdisk。
#
# 2026-12-17 夜（分支 crypto-4.1）：重新打开解密，blob 全部恢复。
#
# 注意 system/lib 下这 5 个 .so 的目标目录改成了 /vendor/lib（不是 /system/lib）：
#   run #77 报过 ".../recovery/root/system/lib/android.hardware.keymaster@3.0.so
#   overriding commands ..."，run #79 又报 4.0.so 同一个错 —— 因为 TW_INCLUDE_CRYPTO
#   让 build 自己就把 keymaster@3.0/4.0/4.1、gatekeeper@1.0、libion 装进 ramdisk 的
#   /system/lib，PRODUCT_COPY_FILES 再写同一个 target 直接打挂编译。
#   但 vendor HAL（qseecomd / keymaster@4.1 / gatekeeper）运行时确实需要这几个，
#   与其猜"哪几个 build 会装"，不如统一放 /vendor/lib：那里没有别的模块写，
#   永远不会冲突，而且 vendor 进程的 DT_NEEDED 查找顺序本来就先 /vendor/lib。
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilt/vendor/etc/vintf/manifest.xml:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/vintf/manifest.xml

PRODUCT_COPY_FILES += \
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
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.keymaster@4.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.keymaster@4.0.so \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.keymaster@4.1.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.keymaster@4.1.so \
    $(LOCAL_PATH)/prebuilt/system/lib/android.hardware.gatekeeper@1.0.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/android.hardware.gatekeeper@1.0.so \
    $(LOCAL_PATH)/prebuilt/system/lib/libion.so:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/lib/libion.so
