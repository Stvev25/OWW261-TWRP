# 12 三设备（231 / 251 / 261）同步与移除「覆盖官方 recovery」

时间：2026-12-19

## 1. 这次做的事

1. 把 OWW251 树（分支 `crypto-4.1`）的通用改动同步进 OWW231 树；
2. 用 OWW251 树派生 OWW261 树，推成它的第一个可用版本；
3. 三棵树**同时删除「覆盖官方 recovery」的功能**；
4. 三台各跑一次 Actions 构建。

## 2. 同步内容（251 → 231）

| 项 | 说明 |
| --- | --- |
| `patches/0001..0004` | keymaster 4.1 直取、解密流程（Parse_Users / KeyStorage 重试）、硬件包裹密钥、keymaster 等待重试 |
| `recovery/root/init.recovery.qcom.rc` | 以 251 为准整份替换：permissive、binderfs 链接、`on fs` 里起 qseecomd/qseecom-service、keystore 目录、fix-bcb |
| `recovery/root/system/etc/{recovery,twrp}.fstab` | `/data` 补 `wrappedkey` + `keydirectory=/data/unencrypted/key`；修 `inlinecrypt latemount` 少逗号（会被解析成一个 flag，导致 `inlinecrypt` 与 `latemount` 都失效） |
| `system/bin/` | 增 `fix-bcb.sh`、`rebootsystem.sh`、`start-hal.sh`、`start-keymaster.sh`，并更新 `twrp-log-saver.sh` |
| `recovery/root/system/etc/vintf/manifest.xml` | 补 framework VINTF manifest（缺它 hwservicemanager 起不来） |
| `device.mk` | 5 个 keymaster/gatekeeper/libion `.so` 的落点从 `/system/lib` 改为 `/vendor/lib`，绕开 `overriding commands for target` 编译错误 |
| `BoardConfig.mk` | 打开 `RECOVERY_GRAPHICS_FORCE_SINGLE_BUFFER := true` |
| `.github/workflows/build.yml` | 用 251 的版本（含「Apply device patches」与补丁落点校验） |

231 自己的身份字段（`DEVICE_PATH`、`TW_DEVICE_VERSION`、`TW_OVERRIDE_SYSTEM_PROPS`、AVB rollback index、`zImage/dtb/dtbo`）全部保留未动。
231 的 `/persist` 分区仍按原注释保持注释状态（GPT 未确认）。

## 3. OWW261 树

由 251 派生：文件内容里 `OWW251` → `OWW261`，产品文件改名 `twrp_OWW261.mk`，`lunch twrp_OWW261-eng`。

**两个必须先补的坑（已在 `BoardConfig.mk` 里留 TODO）**：

1. `prebuilt/{zImage,dtb.img,dtbo.img}` 现在是 251 的，必须换成从 261 原厂 `recovery.img` 解出来的；
2. `TW_OVERRIDE_SYSTEM_PROPS` 的指纹版本串还是 251 的，要换成 261 真机的 `ro.build.fingerprint`。

不换也能编译，但开机/触摸风险高，且第三方 zip 的 assert 会拒装。

## 4. 移除「覆盖官方 recovery」

删掉的能力（三棵树一致）：

- `recovery/root/system/bin/install-twrp.sh`（dd 到 recovery 分区的脚本）；
- `init.recovery.qcom.rc` 里对应的 `chmod 0755 /system/bin/install-twrp.sh`；
- `twrp.fstab` 里 `/recovery` 的 `flashimg=1` —— Install → Install Image 里不再能选 recovery 分区；
- README / `device.mk` 里相关说明。

保留的：`/boot`、`/super` 仍然有 `flashimg=1`（刷 boot/super 是正常需求），`postrecoveryboot.sh`
仍然删掉原厂 `recovery-from-boot.p` / `install-recovery.sh`（这是防 OTA 把 recovery 顶掉，方向相反，不是「覆盖官方 recovery」）。

需要明确的是：这个改动只关掉「TWRP 自己去写 recovery 分区」的入口。用 fastboot 刷 recovery.img 不受影响。
