#
# TWRP device tree - OPPO Watch X3 (OWW261), Qualcomm monaco (SDW4100 class)
# Pure 32-bit arm, A-only partitions, dynamic partitions inside /super.
#
# 所有数值均取自真机 GPT / super 元数据 / 原厂 fstab.qcom，不用生成器占位值。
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

# APEX 不拍平（TWRP 12.1 默认行为）
#OVERRIDE_TARGET_FLATTEN_APEX := true

# ---------------------------------------------------------------------------
# 内核 / boot 头（与 stock recovery.img 逐项一致）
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
BOARD_KERNEL_CMDLINE := console=ttyMSM0,115200n8 earlycon=msm_geni_serial,0x4a98000 androidboot.hardware=qcom androidboot.console=ttyMSM0 androidboot.memcg=1 lpm_levels.sleep_disabled=1 video=vfb:640x400,bpp=32,memsize=3072000 msm_rtb.filter=0x237 service_locator.enable=1 swiotlb=2048 vmalloc=300M loop.max_part=7 iptable_raw.raw_before_defrag=1 ip6table_raw.raw_before_defrag=1 cgroup.memory=nokmem,nosocket buildvariant=user androidboot.dynamic_partitions=true androidboot.selinux=permissive
# prebuilt 内核 / dtb / recovery_dtbo（全部取自本机 recovery.img）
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
# 分区（GPT 实测）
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

# /metadata 独立分区（userdata 为 metadata 加密 + wrappedkey，必须有）
BOARD_USES_METADATA_PARTITION := true

# 动态分区：真机 super 元数据里组名是 qti_dynamic_partitions，
# 只包含 system / system_ext / vendor / product（没有 odm！）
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

# recovery.fstab 会被当作 /system/etc/recovery.fstab 打进 ramdisk，
# init / fastbootd 用它；TWRP 自己优先读同目录的 twrp.fstab。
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
# 与 OWW221 对齐：不再用 2099-12-31 占位（会让 Keymaster 版本绑定方向错）。
# 运行时仍由 bootstrap 用设备真实 build.prop 覆盖。
PLATFORM_SECURITY_PATCH := 2024-03-05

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
## 如果修好解密后仍然“界面一动就闪”，再打开下面这行（msm 面板上双缓冲每帧
# FBIOPUT_VSCREENINFO + FBIOPAN_DISPLAY 会持续闪）：
#
# 2026-12-17：已打开。TWRP 11 的 minuitwrp/graphics_fbdev.cpp 里，
# 只要 smem_len 够大就会自动开双缓冲，每帧 set_displayed_framebuffer() ->
# FBIOPUT_VSCREENINFO(yoffset) + FBIOPAN_DISPLAY，本机 msm 面板在 recovery 下
# 对这种“逐帧改 yoffset 再 pan”的处理有毛刺，表现就是画面一动就闪/抖。
# 定义 RECOVERY_GRAPHICS_FORCE_SINGLE_BUFFER 后走单缓冲：直接往 mmap 的
# fb0 上画，不再 pan，代价是没有双缓冲的防撕裂，但稳。
# 这个宏由 minuitwrp/libminuitwrp_defaults.go 读 make 变量后加 -D，写入有效。
RECOVERY_GRAPHICS_FORCE_SINGLE_BUFFER := true
TW_INPUT_BLACKLIST := "hbtp_vm"
TW_USE_TOOLBOX := true
TW_EXCLUDE_TWRPAPP := true
TW_NO_SCREEN_TIMEOUT := true
TW_NO_HAPTICS := true
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 128
TW_BRIGHTNESS_PATH := /sys/class/backlight/panel0-backlight/brightness
TW_DEVICE_VERSION := OWW261
TW_SKIP_COMPATIBILITY_CHECK := true

# 本机 ABL 不传 androidboot.usbcontroller，TWRP 自带的 legacy android_usb init rc
# 和 configfs 触发器都拿不到 UDC 名，adb/MTP 会整体失效。
# 这里关掉 TWRP 的默认 USB init，改用设备树里的 recovery/root/init.recovery.usb.rc
#（configfs + ffs.mtp 全套，UDC 名在 init.recovery.qcom.rc 里写死）。
# TW_EXCLUDE_DEFAULT_USB_INIT 不要开：TWRP 11 的 init.rc 本身已经带完整 configfs
# （adb / sideload / fastboot 的 g1 建链、functionfs 挂载、UDC 绑定全在里面）。
# 再自己写一份 init.recovery.usb.rc 会和它抢同一个 g1，adb 反而起不来。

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
#
# ##########################################################################
# 2026-12-17：先关掉 /data 解密（本次改动）
# ##########################################################################
# 关掉的原因（真机日志，见 docs/06_FBE解密崩溃定位与修复.md）：
#   TWRP 的 fscrypt 路径要 android.hardware.keymaster@4.0::IKeymasterDevice/default，
#   本机 /vendor/bin/hw 只有 4.1-service-qti，lazy 拉起必然失败；而在
#   hwservicemanager 拿不到 framework VINTF 的情况下，KmDevice::enumerateAvailableDevices()
#   直接 CHECK 失败 -> SIGABRT -> init 每 ~5 秒重新拉起 recovery -> 屏幕一闪一闪。
#   这条链子在本机 recovery 里没跑通过，继续开着只会一直崩 + 一直闪。
#
# 关掉之后的行为：
#   TWRP 不再编译/链接 libcryptfsfde、libtwrpfscrypt、keystore，不解 fscrypt，
#   不碰 keymaster / gatekeeper / qseecom（device.mk 里的 blob 和
#   init.recovery.qcom.rc 里那几个 HAL 服务也一起注释掉了）。
#   /data 会以“加密、无法解密”的状态显示，需要解密就 Format Data 或进系统处理。
#
# 为什么是“注释掉”而不是写 false：bootable/recovery/Android.mk 里有一处
#   ifneq ($(TW_INCLUDE_CRYPTO),)  —— 只要变量非空（连 false 也算）就会把
#   vold_prepare_subdirs / fscryptpolicyget / servicemanager 这些塞进 ramdisk。
#   所以要让解密真正彻底关掉，必须让这几个变量保持未定义。
#
# 想重新打开：解注释下面三行，同时把 device.mk 的 crypto blob 段和
# init.recovery.qcom.rc 的 HAL 服务段一起解注释，并且先解决 keymaster 4.0 实例问题。
# 2026-12-27：重新启用 FBE 解密（配合 framework VINTF manifest + SELinux permissive
# + keymaster@4.1 延迟启动器 + twrp.fstab keydirectory + recovery.fstab 合法 5 列格式）。
# 注意：本机无 dm-default-key，fstab 中不要写 metadata_encryption=。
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

# ---------------------------------------------------------------------------
# binder 协议对齐（2026-12-28，v5）
#
# 本机内核 5.4.210 armv7l 已不再提供 32 位 binder 兼容（/proc/config.gz 里没有
# CONFIG_ANDROID_BINDER_IPC_32BIT），驱动只认协议 8；而 TWRP 默认在
# TARGET_USES_64_BIT_BINDER != true 且 TARGET_IS_64_BIT != true 时会让
# build/make/core/soong_config.mk 把 BINDER32BIT 设成 true，libbinder 就带着
# -DBINDER_IPC_32BIT 编成协议 7。真机现象就是 servicemanager /
# vndservicemanager / vendor.qseecomd 全部秒退，只有一句
#   Binder driver '/dev/binder' could not be opened.  Terminating.
# （open() 本身是成功的，是紧随其后的 ioctl(BINDER_VERSION) 版本不匹配。）
# 上面那行 false 保持不动，这里用"后赋值覆盖"的方式改成 true，不动原有内容。
# ---------------------------------------------------------------------------
TARGET_USES_64_BIT_BINDER := true

