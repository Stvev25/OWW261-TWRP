# OWW261 /data 解密（纯 FBE）+ 刷原厂 ROM 说明

## 1. 结论先行

OWW261 的 `/data` 是 **file-based encryption（FBE）**，原厂 `fstab.qcom` 里只有：

```
fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0
```

**没有** `metadata_encryption=`、**没有** `keydirectory=`（`/metadata` 上那个 `wrappedkey` 是
`checkpoint=fs` 用的，与 data 加密无关）。所以：

- `BoardConfig.mk` 只需要 `TW_INCLUDE_CRYPTO := true` + `TW_INCLUDE_CRYPTO_FBE := true`；
- `twrp.fstab` / `recovery.fstab` 的 `/data` **只写 `fileencryption=`**；
- 不要写 `metadata_encryption=` / `keydirectory=`（会让 TWRP 去解一层不存在的 dm-default-key，
  日志出现 `Unable to decrypt metadata encryption`，然后重试、重启、黑屏）；
- 不要开 `TW_CRYPTO_USE_SYSTEM_VOLD`（它只走 FDE 的 `/system/bin/vdc cryptfs`）。

## 2. 「解密后 logo 一闪一闪」的真正机制

| 环节 | 事实 |
| --- | --- |
| 谁会熄屏 | 这棵树开了 `TW_NO_SCREEN_TIMEOUT := true`，`gui/blanktimer.cpp` 的 `blank()` / `resetTimerAndUnblank()` / `checkForTimeout()` 被整段 `#ifndef` 编译掉 → TWRP **不会**自己熄屏 |
| 唯一变黑的地方 | `minuitwrp/graphics_fbdev.cpp` 的 `fbdev_init()` 末尾：`fbdev_blank(true)`（ioctl `FBIOBLANK` / `FB_BLANK_POWERDOWN`）→ 立刻 `fbdev_blank(false)` |
| 什么时候跑 | `fbdev_init()` 只在 `gui_init()` 里调用 |
| 推论 | **黑一次 = 恢复程序重启一次**。数一下 `grep -c "Starting TWRP" /tmp/recovery.log` 就是黑屏次数；`gui_init()` 里 `gui_loadResources()` 之后重新进主界面，就成了「亮→黑→亮」 |
| 为什么会重启 | crypto 初始化的致命错误。旧 fstab 的 `/data` 缺 `fileencryption=` → `TWPartition::Is_FBE` 为 false（它只看 `keydirectory=` 决定的 `Key_Directory`，而 `fbe.contents` / `fbe.filenames` 也取不到）→ TWRP 掉进 FDE 分支 `cryptfs_check_footer()`，FBE 设备上必然失败：`Could not mount /data and unable to find crypto footer` |

因此修复方向不是去关屏保，而是**把 crypto 链路修通**（另外两个诱因也一并处理：keymaster HAL 的
`@3.0.so` 缺链导致 `CANNOT LINK`，以及 `Post_Decrypt()` 会重跑 `/data/cache/command`）。

## 3. 本版改动清单

1. `recovery/root/system/etc/twrp.fstab`、`.../recovery.fstab`：`/data` 补
   `fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0`，并确认没有 metadata 相关 flag。
2. `BoardConfig.mk`：`TW_INCLUDE_CRYPTO` / `TW_INCLUDE_CRYPTO_FBE` 打开；删掉无意义的
   `TW_SCREEN_BLANK_ON_BOOT`（`TW_NO_SCREEN_TIMEOUT` 下它是死代码），注释里给了
   `RECOVERY_GRAPHICS_FORCE_SINGLE_BUFFER := true` 作为「若仍闪屏」的备选；`TW_OZIP_DECRYPT_KEY` 留占位说明。
3. blobs：`prebuilt/vendor/bin/{qseecomd, hw/vendor.qti.hardware.qseecom@1.0-service,
   hw/android.hardware.keymaster@4.1-service-qti, hw/android.hardware.gatekeeper@1.0-service-qti}`
   + 对应 `vendor/lib/*` + `vendor/etc/{init,vintf}`；`prebuilt/system/lib/` 放
   `android.hardware.keymaster@4.0.so`、`@4.1.so`、`android.hardware.gatekeeper@1.0.so`、`libion.so`。
   **`@4.0/@4.1` 都 NEEDED `android.hardware.keymaster@3.0.so`，这个 32 位库必须从本机
   `/system/lib` 或 `/vendor/lib` 提取后补进 `prebuilt/system/lib/`，否则 keymaster 服务起不来。**
4. `device.mk`：把上面这些全部 `PRODUCT_COPY_FILES` 到 `$(TARGET_COPY_OUT_RECOVERY)/root/...`
   （只放在 `recovery/root` 里而没写进 device.mk 的话，`TARGET_RECOVERY_DEVICE_DIRS` 也会带进去，
   但显式列出更稳，方便 diff）。
5. `init.recovery.qcom.rc`：删掉对 vendor rc 的 `import`（其中 `qseecomd.rc` 有 `on init: wait /dev/qseecom`，
   会**阻塞 init**），改为本地定义四个服务；`on init` 建 `/dev/binderfs/{binder,hwbinder,vndbinder}`
   符号链接；`on boot` 给 `/dev/qseecom`（`system:drmrpc 0660`）、`/dev/ion`（`system:system 0660`）
   修正属主并 `start` 四个服务。
6. 新增 `recovery/root/system/bin/twrp-crypto-check.sh`：一键打印 `ro.crypto.*`、`fbe.*`、
   `/data/unencrypted/key/version`、gatekeeper key / spblob、两个 fstab 的 `/data` 行、三个 HAL 的
   `ldd` 断链、keystore 与服务状态、`recovery.log` 关键行、`Starting TWRP` 次数。
7. 新增 `recovery/root/system/bin/postrecoveryboot.sh`（TWRP 启动后会执行，用它把 log 落到 `/cache`，方便取回）。

## 4. adb sideload 与刷 OPPO 官方 ROM

- sideload 靠 `recovery/root/init.recovery.usb.rc` 里的 `on property:sys.usb.ffs.ready=1 && ...sideload...`
  规则 + init rc 把 `sys.usb.controller` 写死（ABL 不传 `ro.boot.usbcontroller`，不写死 gadget 绑不上）。
- TWRP 里 `Advanced → ADB Sideload` 后 PC 端 `adb sideload rom.zip`。
- OPPO 官方包是 `.ozip`：TWRP 只有在 `TW_OZIP_DECRYPT_KEY` 为**本机 32 位 hex key** 时才能解
  （`Android.mk` 里 `TW_OZIP_DECRYPT_KEY` 非空才编 `ozip_decrypt`）；没有 key 就在 PC 上先解成 `.zip`
  （OPPO 的 ozip 工具），再用 sideload 或 `adb push` + TWRP 安装。
- 刷完 OPPO ROM 后 `/data` 会被重新格式化成 FBE，第一次进系统需要重新设置锁屏 → 那之后 TWRP 解密用的
  就是新口令，属正常。

## 5. 实机自检顺序

```sh
# TWRP 终端
twrp-crypto-check.sh
cat /tmp/crypto-check.log
```

1. `init.svc.vendor.keymaster-4-1` / `gatekeeper-1-0` / `vendor.qseecomd` 是否 `running`；
2. `ldd` 有没有 `not found`（有就补对应 32 位 `.so`）；
3. 输入锁屏口令后 `ro.crypto.state` 是否变 `encrypted`、`mount | grep /data` 是否挂上；
4. `Starting TWRP` 计数是否仍 >1（>1 就是还在重启，看 `recovery.log` 里第一条 fatal）。
