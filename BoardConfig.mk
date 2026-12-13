#
# TWRP device tree - OPPO Watch X (OWW261), Qualcomm monaco (SDW4100 class)
# Pure 32-bit arm, A-only partitions, dynamic partitions inside /super.
#
# 平台与 OWW251(Watch X2) 同源：dtb / recovery_dtbo 与本机原厂 recovery.img 完全一致，
# 仅内核 zImage 与 build_default.prop 不同（见 docs/01、docs/02）。
# 分区尺寸仍取自同平台实测值，刷机前建议按 docs/05 第 0 步核对 GPT。
#

DEVICE_PATH := device/oppo/OWW261

# 允许最小 manifest
ALLOW_MISSING_DEPENDENCIES := true

# ---------------------------------------------------------------------------
# 架构（纯 32 位，无 abilist64）
# ---------------------------------------------------------------------------
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a53
TARGET_CPU_VARIANT_RUNTIME := cortex-a53
TARGET_USES_64_BIT_BINDER := false
TARGET_SUPPORTS_32_BIT_APPS := true
TARGET_SUPPORTS_64_BIT_APPS := false

# ---------------------------------------------------------------------------
# 平台
# ---------------------------------------------------------------------------
TARGET_BOARD_PLATFORM := monaco
TARGET_BOOTLOADER_BOARD_NAME := monaco
TARGET_NO_BOOTLOADER := true
TARGET_NO_RADIOIMAGE := true
TARGET_SCREEN_DENSITY := 320

# ---------------------------------------------------------------------------
# 内核 / boot 头（与本机 stock recovery.img 逐项一致）
# ---------------------------------------------------------------------------
BOARD_BOOTIMG_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x01000000
BOARD_KERNEL_TAGS_OFFSET := 0x00000100
BOARD_DTB_OFFSET := 0x01f00000
BOARD_KERNEL_PAGESIZE := 4096

# 末尾的 androidboot.dynamic_partitions=true 是给 fastbootd / liblp 用的：
# stock 的 build_default.prop 里写死了 ro.boot.dynamic_partitions=true，
# TWRP 没有这个 prop，只能从 cmdline 补。
BOARD_KERNEL_CMDLINE := console=ttyMSM0,115200n8 earlycon=msm_geni_serial,0x4a98000 androidboot.hardware=qcom androidboot.console=ttyMSM0 androidboot.memcg=1 lpm_levels.sleep_disabled=1 video=vfb:640x400,bpp=32,memsize=3072000 msm_rtb.filter=0x237 service_locator.enable=1 swiotlb=2048 vmalloc=300M loop.max_part=7 iptable_raw.raw_before_defrag=1 ip6table_raw.raw_before_defrag=1 cgroup.memory=nokmem,nosocket buildvariant=user androidboot.dynamic_partitions=true

# prebuilt 内核 / dtb / recovery_dtbo（全部取自本机 OWW261 recovery.img，2026-10 版本）
TARGET_FORCE_PREBUILT_KERNEL := true
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/zImage
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilt/dtb.img
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img
BOARD_INCLUDE_RECOVERY_DTBO := true
BOARD_KERNEL_IMAGE_NAME := zImage

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOTIMG_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)
BOARD_MKBOOTIMG_ARGS += --os_version 11.0.0 --os_patch_level 2024-03

# ---------------------------------------------------------------------------
# 分区
# ---------------------------------------------------------------------------
BOARD_BOOTIMAGE_PARTITION_SIZE := 33554432        # 65536 sectors = 32 MiB
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864    # 131072 sectors = 64 MiB
BOARD_CACHEIMAGE_PARTITION_SIZE := 268435456      # 256 MiB
BOARD_FLASH_BLOCK_SIZE := 262144

BOARD_HAS_LARGE_FILESYSTEM := true
BOARD_SYSTEMIMAGE_PARTITION_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_COPY_OUT_VENDOR := vendor

# /metadata 独立分区（stock fstab 里有独立 metadata 条目）
BOARD_USES_METADATA_PARTITION := true

# 动态分区：同平台 super 组名 qti_dynamic_partitions，
# 只有 system / system_ext / vendor / product（原厂 fstab 里的 odm 在 super 里不存在）
BOARD_SUPER_PARTITION_SIZE := 4294967296
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext vendor product
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 4290772992

# ---------------------------------------------------------------------------
# Recovery
# ---------------------------------------------------------------------------
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
BOARD_HAS_NO_SELECT_BUTTON := true
BOARD_SUPPRESS_SECURE_ERASE := true

TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/system/etc/recovery.fstab

# recovery/root/** 整体拷进 ramdisk 根目录（init rc、fstab、rebootedl.sh 等）
TARGET_RECOVERY_DEVICE_DIRS += $(DEVICE_PATH)

# ---------------------------------------------------------------------------
# AVB（保持与原镜像一致；解锁状态下不校验）
# ---------------------------------------------------------------------------
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3
BOARD_AVB_RECOVERY_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA4096
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := 1
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 0
PLATFORM_SECURITY_PATCH := 2099-12-31

# ---------------------------------------------------------------------------
# TWRP 基本配置
# ---------------------------------------------------------------------------
TW_THEME := portrait_hdpi
TW_ROUND_SCREEN := true
TW_EXTRA_LANGUAGES := true
TW_DEFAULT_LANGUAGE := zh_CN
TW_SCREEN_BLANK_ON_BOOT := true
TW_USE_TOOLBOX := true
TW_EXCLUDE_TWRPAPP := true
TW_NO_SCREEN_TIMEOUT := true
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 128
TW_BRIGHTNESS_PATH := /sys/class/backlight/panel0-backlight/brightness
TW_DEVICE_VERSION := OWW261
TW_SKIP_COMPATIBILITY_CHECK := true

# 触摸：本机 dtbo 里是 focaltech@38（fts），不是 OWW251 的 hbtp。
# 先按 fts 系列常见设备名加黑名单，实机若触摸无响应按 docs/05 用 getevent -p 换掉。
TW_INPUT_BLACKLIST := "hbtp_vm"

# 本机 ABL 不传 androidboot.usbcontroller，TWRP 自带的 legacy android_usb init rc
# 拿不到 UDC 名，adb/MTP 会整体失效。关掉默认 USB init，用设备树里的
# recovery/root/init.recovery.usb.rc（configfs + ffs.mtp 全套，UDC 名在 qcom rc 里写死）。
TW_EXCLUDE_DEFAULT_USB_INIT := true

# 运行时覆盖系统 prop：第三方 zip 的 updater assert 查 ro.product.name / device
TW_OVERRIDE_SYSTEM_PROPS := "ro.build.fingerprint=OPPO/OWW261/OWW261:11/RKQ1.220916.001.11_A.318.261019124757/01:user/release-keys;ro.product.name=OWW261;ro.product.device=OWW261;ro.product.model=OWW261;ro.product.brand=OPPO;ro.product.manufacturer=OPPO;ro.hardware=qcom"

# ---------------------------------------------------------------------------
# 修复 1：动态分区必须开这个才会 map /dev/block/mapper/*
# ---------------------------------------------------------------------------
TW_INCLUDE_LOGICAL := true

# ---------------------------------------------------------------------------
# 修复 2：fastbootd（Reboot 菜单的 Fastboot 项 + sys.usb.config=fastboot）
# ---------------------------------------------------------------------------
TW_INCLUDE_FASTBOOTD := true

# ---------------------------------------------------------------------------
# 修复 3：EDL / Download 菜单项（对应主题里的 tw_edl_mode / tw_download_mode）
# ---------------------------------------------------------------------------
TW_HAS_EDL_MODE := true
TW_HAS_DOWNLOAD_MODE := true

# ---------------------------------------------------------------------------
# /data 加密：与 OWW251 树保持一致，先不编 crypto（先按 stock fstab 的
# fileencryption=aes-256-xts 判断本机是否真加密）。若 Mount→Data 提示需要密码，
# 再打开下面几行并补 vendor keymaster/gatekeeper blobs：
#TW_INCLUDE_CRYPTO := true
#TW_INCLUDE_CRYPTO_FBE := true
#TW_INCLUDE_FBE_METADATA_DECRYPT := true
#TW_CRYPTO_USE_SYSTEM_VOLD := true
