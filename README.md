# OPPO Watch X (OWW261) — TWRP 设备树

由 OWW251（Watch X2）那棵树派生，内核 / dtb / dtbo / 属性全部换成 **OWW261 本机 2026-10 固件** 的。
平台同为 Qualcomm monaco（SDW4100 class），纯 32 位 arm、A-only、super 动态分区。

| 项 | 值 |
| --- | --- |
| 机型 | OPPO Watch X |
| 设备代号 | OWW261 |
| 固件基线 | OWW261_11_A.221（OWW261_11.A.221_2210_202610092014） |
| fingerprint | OPPO/OWW261/OWW261:11/RKQ1.220916.001.11_A.318.261019124757/01:user/release-keys |
| hardware id | XJ911（separate.soft 23912） |
| 屏幕 | 466×466 圆形（1.43" AMOLED，326ppi） |
| 内核 | 32-bit ARM zImage，prebuilt/zImage 取自本机 recovery.img |
| 动态分区组 | qti_dynamic_partitions：system / system_ext / vendor / product |

## 编译

```bash
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-11
repo sync -j8
mkdir -p device/oppo && cp -a <本仓库> device/oppo/OWW261
source build/envsetup.sh && lunch twrp_OWW261-eng && m recoveryimage
```

产物 `out/target/product/OWW261/recovery.img`。

## 刷入

```sh
adb push recovery.img /tmp/
adb shell dd if=/tmp/recovery.img of=/dev/block/bootdevice/by-name/recovery
adb reboot recovery
```

## /data 解密（纯 FBE）

本机 `/data` 是 **file-based encryption**，原厂 `fstab.qcom` 的 `/data` 只有
`fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0`，**没有**
`metadata_encryption=` / `keydirectory=`。所以本版：

- `BoardConfig.mk` 打开 `TW_INCLUDE_CRYPTO` + `TW_INCLUDE_CRYPTO_FBE`；
- 两个 fstab 的 `/data` 只带 `fileencryption=`；
- 补进 qseecomd / qseecom@1.0 / keymaster@4.1 / gatekeeper@1.0 及其依赖，`prebuilt/system/lib`
  里的 `android.hardware.keymaster@4.0.so`、`@4.1.so`、`gatekeeper@1.0.so`、`libion.so`；
- `init.recovery.qcom.rc` 里不 import vendor rc（`qseecomd.rc` 的 `wait /dev/qseecom` 会卡住 init），
  自己定义四个服务 + binderfs 链接 + `/dev/qseecom`、`/dev/ion` 的属主修正。

**「解密后 logo 一闪一闪」的结论**：开了 `TW_NO_SCREEN_TIMEOUT` 之后全树唯一会变黑的地方是
`fbdev_init()` 里的 `FBIOBLANK(FB_BLANK_POWERDOWN)`，而它只在 `gui_init()` 里跑 →
**黑一次 = 恢复程序重启一次**。触发重启的是 crypto 初始化失败（旧 fstab 缺 `fileencryption=`，
TWRP 掉进 FDE 分支必然报 `unable to find crypto footer`）。`grep -c "Starting TWRP" /tmp/recovery.log`
就是黑屏次数，可以拿来验证修好没修好。

**仍需补的一个库**：`android.hardware.keymaster@3.0.so`（32 位）。`prebuilt/system/lib` 里的
`@4.0 / @4.1` 都 NEEDED 它，缺了 keymaster 服务会 `CANNOT LINK`。可以从本机 `/system/lib` 或
`/vendor/lib` 提出来放进 `prebuilt/system/lib/`。

进 TWRP 后在终端跑 `twrp-crypto-check.sh`，会打印 crypto 属性、两个 fstab 的 `/data` 行、
三个 HAL 的 `ldd` 断链、keystore 与服务状态和 `recovery.log` 关键行。
详见 `docs/06_解密与刷ROM说明.md`。

## 目录

```
BoardConfig.mk                 # boot 头、分区、TW_* 开关
device.mk / twrp_OWW261.mk      # product 配置
recovery/root/init.recovery.qcom.rc    # /dev/block 链接、UDC 名兜底
recovery/root/init.recovery.usb.rc     # configfs gadget：adb / mtp / fastboot / sideload
recovery/root/system/etc/twrp.fstab    # TWRP 挂载表
recovery/root/system/etc/recovery.fstab# init + fastbootd 用（fs_mgr 格式）
recovery/root/system/bin/rebootedl.sh  # EDL 兜底
recovery/root/system/bin/twrp-crypto-check.sh  # /data 解密自检
recovery/root/system/bin/postrecoveryboot.sh   # 启动后 hook，把 log 落到 /cache
prebuilt/                      # 本机 zImage / dtb / recovery_dtbo + crypto blobs
docs/                          # 镜像解析证据 + 与 OWW251 树的差异 + 验证清单
.github/workflows/build.yml    # 云编译（手动触发）
```

## 2026-12-17 更新：/data FBE 解密崩溃已定位

实机抓日志确认，反复重启（SIGABRT）的根因不是 fscrypt：

1. SELinux 是 Enforcing，`hwservicemanager` 打不开 `/dev/binder` 自己先 abort；
2. ramdisk 缺 framework VINTF manifest（`/system/etc/vintf/manifest.xml`），
   libhidltransport 找不到 `android.hidl.manager@1.2`，TWRP 的 `Keymaster()`
   `CHECK` 失败直接 `SIGABRT`。

修好这两条后 TWRP 不再崩，当前卡在 `keymaster@4.0` 实例注册（本机只有 4.1 服务）。
完整证据、抓日志方法、可复用文件见 `docs/` 下的 FBE 文档与 `docs/fbe-fix/`。
