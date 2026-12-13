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

## 目录

```
BoardConfig.mk                 # boot 头、分区、TW_* 开关
device.mk / twrp_OWW261.mk      # product 配置
recovery/root/init.recovery.qcom.rc    # /dev/block 链接、UDC 名兜底
recovery/root/init.recovery.usb.rc     # configfs gadget：adb / mtp / fastboot / sideload
recovery/root/system/etc/twrp.fstab    # TWRP 挂载表
recovery/root/system/etc/recovery.fstab# init + fastbootd 用（fs_mgr 格式）
recovery/root/system/bin/rebootedl.sh  # EDL 兜底
prebuilt/                      # 本机 zImage / dtb / recovery_dtbo
docs/                          # 镜像解析证据 + 与 OWW251 树的差异 + 验证清单
.github/workflows/build.yml    # 云编译（手动触发）
```
