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
TW_THEME := watch_mdpi
TW_ROUND_SCREEN := true
TW_EXTRA_LANGUAGES := true
TW_DEFAULT_LANGUAGE := zh_CN
# TW_SCREEN_BLANK_ON_BOOT 在本机上没有意义：下面开了 TW_NO_SCREEN_TIMEOUT，
# gui/blanktimer.cpp 里 blank()/resetTimerAndUnblank() 的函数体整段被 #ifndef 编译掉，
# 这一行不会产生任何 blank/unblank 动作。真正会黑一下面板的只有
# minuitwrp/graphics_fbdev.cpp 的 fbdev_init() 末尾那对 FBIOBLANK(POWERDOWN/UNBLANK)，
# 也就是说：每黑一次 = GUI 重新初始化/恢复程序重启一次，别把这行当熄屏开关用。
#TW_SCREEN_BLANK_ON_BOOT := true
# 如果修好解密后仍然“界面一动就闪”，再打开下面这行（msm 面板上双缓冲每帧
# FBIOPUT_VSCREENINFO + FBIOPAN_DISPLAY 会持续闪）：
#RECOVERY_GRAPHICS_FORCE_SINGLE_BUFFER := true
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
# TW_EXCLUDE_DEFAULT_USB_INIT 不要开：TWRP 11 的 init.rc 本身已经带完整 configfs
# （adb / sideload / fastboot 的 g1 建链、functionfs 挂载、UDC 绑定全在里面）。
# 再自己写一份 init.recovery.usb.rc 会和它抢同一个 g1，adb 反而起不来。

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
# /data 解密：本机是 FBE（file-based），没有 metadata 加密
# ---------------------------------------------------------------------------
# 依据：原厂 recovery.fstab 的 /data 只有
#   fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0
# 没有 metadata_encryption= / keydirectory=（/metadata 上的 wrappedkey 是给
# checkpoint=fs 用的，不是 metadata 加密）。所以这台机没有 dm-default-key，
# 千万不要给 /data 写 metadata_encryption / keydirectory，否则 TWRP 会去解
# 一个根本不存在的 metadata 加密层，日志里只剩
# “Unable to decrypt metadata encryption”。
#
# TW_INCLUDE_CRYPTO 打开后，TWRP 11 的 bootable/recovery/Android.mk 会自动补
# -DUSE_FSCRYPT -DTW_INCLUDE_FBE -DTW_INCLUDE_FBE_METADATA_DECRYPT，并链
# libcryptfsfde / libtwrpfscrypt / keystore / keystore_auth，下面三行写全只是表明意图。
#
# 解密链路（缺任何一环 = 输密码后解不开，而且因为反复重试/重启，屏幕会一闪一闪）：
#   1) fstab：twrp.fstab 与 recovery.fstab 的 /data 都必须有 fileencryption=。
#      partition.cpp 靠它设 fbe.contents / fbe.filenames，Decrypt_User 算
#      gatekeeper 口令 hash 时要用，缺了就是永远校验不过。
#   2) keymaster：解 synthetic password 走 keystore -> keymaster。
#      vendor 的 android.hardware.keymaster@4.1-service-qti 硬依赖
#      android.hardware.keymaster@3.0.so（@4.0 / @4.1 的 .so 本身都 NEEDED 它），
#      ramdisk 里缺这个 lib 就会 CANNOT LINK EXECUTABLE，随后每次解密都失败。
#   3) gatekeeper：口令校验走 android.hardware.gatekeeper@1.0-service-qti。
#   4) weaver：如果 ROM 把 SID 存 weaver，还要 android.hardware.weaver@1.0-service；
#      只用 gatekeeper 的话不需要（本树没带 weaver blob）。
#   5) keystore：Decrypt.cpp 会 ctl.start keystore 并最多重试 50 次，
#      ramdisk 里必须有 /system/bin/keystore（TW_INCLUDE_CRYPTO 会带 keystore 模块）。
#
# 注意：TW_CRYPTO_USE_SYSTEM_VOLD 只适用于 FDE（走 /system/bin/vdc cryptfs），
# 本机是 FBE，开了也没用，别开。
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := true

# ---------------------------------------------------------------------------
# 刷 OPPO 官方 ROM（.ozip）
# ---------------------------------------------------------------------------
# OPPO 的 ROM 包是 AES 加密的 .ozip：只有编译时写死了 key，TWRP 才会编出
# /system/bin/ozip_decrypt，Install 页选到 .ozip 时先解密再当 zip 刷
# （gui/action.cpp: 路径以 ozip 结尾 -> ozip_decrypt key path）。
# key 是 16 字节（32 个十六进制字符），是机型/ROM 家族级的，必须从本机固件里提，
# 不能猜；拿到后取消下面注释即可让 TWRP 直接刷官方 ROM：
#TW_OZIP_DECRYPT_KEY := 00112233445566778899aabbccddeeff
#
# 没有 key 的替代方案（等效）：
#   PC 端用 ozipdecrypt / OFP 解包工具把 .ozip 解成 .zip，push 到 /sdcard 再刷。
# 另外 TWRP 已经被 TW_SKIP_COMPATIBILITY_CHECK + TW_OVERRIDE_SYSTEM_PROPS 处理过，
# 官方 zip 里 updater-script 的 assert 查 ro.product.device 能通过。
