# 08 解密实验：keymaster 4.1 兜底枚举（分支 `crypto-4.1`）

> 这是**实验分支**，主线 `main` 上仍然是"关掉解密、不闪屏"的稳定版（run #78 / `99e80d5`）。
> 实验失败随时 `git checkout main` 回退，稳定镜像不受影响。

## 一句话结论

解密解不开**不是**因为缺 TEE blob，也不是因为 keymaster 4.1 在 recovery 里不兼容，而是
**TWRP 11 用 @4.0 描述符去枚举，本机只注册了 @4.1 实例，于是根本找不到**。
`IKeymasterDevice@4.1` 是 `@4.0` 的超集（`hardware/interfaces/keymaster/4.1/IKeymasterDevice.hal:40`），
所以拿到 4.1 实例后原来的 4.0 调用全都能用 —— 需要补的只是"怎么找到它"。

## 为什么之前会闪屏

1. `crypto/fscrypt/Keymaster.cpp` 里 `KmDevice = km::support::Keymaster`，
   而 4.1 support 库的 `Keymaster4.h` 写着
   `using WrappedIKeymasterDevice = V4_0::IKeymasterDevice;`
   —— 枚举按 @4.0 描述符走 `listManifestByInterface` + `getService`。
2. 本机 `/vendor/etc/vintf/manifest.xml` 只有 `android.hardware.keymaster@4.1::IKeymasterDevice/default`。
3. 于是每轮都去 lazy 拉起 4.0 实例、失败，TWRP 每秒重试：
   `android.hardware.keymaster@4.0::IKeymasterDevice/default is not registered, trying to start it as a lazy HAL`。
4. 解密反复失败 → recovery 被 init 重拉 → 屏幕一闪一闪。

## 这一版改了什么

| 文件 | 改动 |
| --- | --- |
| `BoardConfig.mk` | 重开 `TW_INCLUDE_CRYPTO` / `TW_INCLUDE_CRYPTO_FBE` / `TW_INCLUDE_FBE_METADATA_DECRYPT` |
| `device.mk` | 恢复 14 个 crypto blob（qseecomd、keymaster@4.1、gatekeeper@1.0、vendor lib）；`keymaster@3.0.so` 仍然不拷（build 自己装，重复即报 `overriding commands`） |
| `patches/0001-crypto-keymaster-4.1-fallback.patch` | **核心**：`@4.0` 枚举为空时，用 `@4.1` 描述符 `getService("default")`，再 `new km::support::Keymaster4(dev, "default")` 塞进集合 |
| `init.recovery.qcom.rc` | `on early-init` 就 `setenforce 0`；`on fs` 建 `/tmp/misc/keystore`、修 `/dev/qseecom` `/dev/ion` 权限；恢复 qseecomd → qseecom-service → keymaster@4.1 → gatekeeper@1.0；新增 TWRP 按需 `ctl.start` 的 `keystore` / `keystore_auth` |
| `system/bin/start-hal.sh`、`start-keymaster.sh` | HAL 的 stdout/stderr 落到 `/tmp/*.log`；keymaster 起之前等 `/dev/qseecom` 和 qseecom-service 就绪；keymaster 用 `oneshot`，崩了不会被 init 反复拉起 |
| `system/etc/vintf/manifest.xml` | 补 framework manifest（`type="framework"`、只写 `android.hidl.manager@1.2`），hwservicemanager 才肯正常仲裁 |
| `twrp.fstab` / `recovery.fstab` | `/data` 加 `keydirectory=/data/unencrypted/key`（`partition.cpp` 里 `Is_FBE` 只在 `Key_Directory` 非空时置 1）；顺手修 `inlinecrypt latemount` 少逗号 |
| `twrp-log-saver.sh` | 多刷 `/tmp/{qseecomd,qseecom-service,km41,gatekeeper}.log` + 一次 `twrp-diag.txt` 环境快照 |
| `build.yml` | `repo sync` 后自动 `patch -p1` 应用 `patches/*.patch`；构建后自检 crypto 产物，缺 `keystore` / `libtwrpfscrypt.so` 直接 fail |

## 刷完怎么判断走到哪一步（不用连电脑）

进系统后（`adb shell` + `su`）把日志捞出来：

```sh
su -c 'ls -l /data/local/tmp/twrp-*'
su -c 'cat /data/local/tmp/twrp-diag.txt'
su -c 'cat /data/local/tmp/twrp-hal-km41.log'
su -c 'cat /data/local/tmp/twrp-recovery.log' > twrp.log
```

对照表：

| 看到什么 | 说明 | 下一步 |
| --- | --- | --- |
| `km41.log` 里 `keymaster: @4.1/default found by 4.1-descriptor fallback` | 兜底生效，keymaster 实例拿到了 | 直接测输密码解密 |
| `km41.log` 有 `--- exec keymaster@4.1-service-qti ---` 之后没有下文，`twrp-diag` 里 `init.svc.vendor.keymaster-4-1=stopped` | HAL 起来了但注册失败/崩溃 | 看 km41.log 里的 linker / TEE 报错，多半是缺 vendor lib 或 qseecom 权限 |
| `recovery.log` 仍在刷 `@4.0 ... not registered` | 补丁没打上或没生效 | 确认 CI 日志里 "Apply device patches" 步骤是否 `grep` 到 `4.1-descriptor fallback` |
| `recovery.log` 有 `Unable to decrypt FBE device` 但不再闪屏 | HAL 链路通了，卡在口令/synthetic password | 这是 gatekeeper 或 keystore 的问题，下一步抓 gatekeeper.log |
| 输密码后 `Failed to decrypt data` | keymaster 拿到了但 KEK 派生不对 | 可能需要 weaver（本机没有）或需要 3.7.1_12 |

## 已知风险（诚实说明）

- `keystore` 二进制是否被 build 装进 ramdisk 尚未实测：`TW_INCLUDE_CRYPTO=true` 时 TWRP 的
  `Android.mk` 会带上 `keystore` 模块，但本树第一次真正编它。CI 自检里已经加了 `test -e`，
  缺了会直接 fail，不会闷着出镜像。
- keymaster 4.1 在 recovery 里能不能 `registerAsService` 成功，是本轮实验的核心未知项。
  服务用了 `oneshot`，失败也只会停在 `stopped`，不会造成反复重启。
- 万一 TWRP 在解密失败时 `CHECK` 崩掉，仍可能闪屏；这种情况下把 `TW_INCLUDE_CRYPTO` 关回去即可。

## 本地解包核验（run #80 已出镜像后做的）

- `recovery.img` 67108864 字节，md5 `f268f29e5179b4cccade3170448e3534`
- ramdisk 内确认存在：`system/bin/keystore`（249 KB）、`system/bin/keystore_auth`、
  `system/bin/start-hal.sh`、`system/bin/start-keymaster.sh`、
  `system/etc/vintf/manifest.xml`（framework）、`vendor/etc/vintf/manifest.xml`（原厂 device）、
  `vendor/bin/{qseecomd, android.hardware.keymaster@4.1-service-qti,
  android.hardware.gatekeeper@1.0-service-qti, vendor.qti.hardware.qseecom@1.0-service}`、
  `system/lib/{libtwrpfscrypt.so, libcryptfsfde.so, android.hardware.keymaster@3.0/4.0/4.1.so,
  android.hardware.gatekeeper@1.0.so, libion.so}`
- **补丁确实编进去了**：字符串 `4.1-descriptor fallback` 出现在
  `system/lib/libtwrpfscrypt.so` 里（Keymaster.cpp 就在这个库里）
- `init.recovery.qcom.rc` 里能查到 `early-init` / `enforce 0` / `tmp/misc/keystore` /
  `vendor.keymaster-4-1` / `start-keymaster.sh`；`twrp.fstab` 有
  `keydirectory=/data/unencrypted/key`

## v2（本次）：把"崩溃循环"改成"降级不崩"

2026-12-17 的实机原始日志把崩溃点钉死在
`crypto/fscrypt/Keymaster.cpp` → `KmDevice::enumerateAvailableDevices()` 的第一句：

```
auto serviceManager = IServiceManager::getService();
CHECK(serviceManager) << "Could not retrieve ServiceManager";
```

也就是说：SELinux enforcing 时 hwservicemanager 自己先死，这一句 CHECK 直接 SIGABRT，
init 再把 recovery 拉起来，才有的黑屏/亮屏反复闪。**v1 的补丁是"枚举之后兜底"，
救不了这个 abort**（abort 发生在兜底之前）。所以 v2 改成：

1. **先直接用 @4.1 描述符** `IKeymasterDevice::getService("default")`，
   拿到就包成 `km::support::Keymaster4` 用（4.1 ⊃ 4.0，原来的 4.0 调用全成立）；
2. **拿不到就不再调用枚举函数**，只打 ERROR 继续跑 —— 这条路上再也不会碰到那条 CHECK；
3. `earlyBootEnded()` 同样处理（它原来也会枚举一次）。

于是最坏情况从"崩到重启循环"变成"解不开，但 TWRP 活着、能备份能格式化"。

配套：`twrp-log-saver.sh` 的 `twrp-diag.txt` 现在每 30 秒刷新一次，除了原来的项还加
SELinux 值、9 个关键服务的 `init.svc.*`、`ps`、dmesg 里的 qseecom/keymaster/binder，
以及 `grep -c "Starting TWRP"`（>1 就是在重启循环，等价于报告里的 crash_counter）。

## v2 镜像核验（run #82）

- `recovery.img` 67108864 字节，md5 `36437af078131866eab7018348e81e0e`
- `system/lib/libtwrpfscrypt.so` 里能查到 `got @4.1::IKeymasterDevice/default directly`、
  `skip 4.0 `、`earlyBootEnded skipped` 三条字符串，说明 v2 逻辑编进去了
- **同一库里 `enumerateAvailableDevices` 出现 0 次** —— 会 CHECK(serviceManager) 的那条路
  在二进制层面已经完全不存在，也就是说这份镜像不可能再因为
  `Could not retrieve ServiceManager` 而 SIGABRT
- `keystore` / `keystore_auth` / `start-keymaster.sh` / framework manifest /
  keymaster@4.1 服务与 lib / `libcryptfsfde.so` 均仍在 ramdisk 内
