# /data FBE 解密崩溃的定位与修复（2026-12-17 实机）

适用：OWW261 / OWW231 / OWW261（三棵树通用），TWRP 3.7.0_11，Android 11，SoC monaco / SW5100。
全部结论来自真机 adb 抓到的日志，不是推测。

---

## 一句话结论

TWRP 反复黑屏/亮屏重启的 **SIGABRT 不是 fscrypt、也不是密钥问题**，是拿不到 hwservicemanager：

```
I recovery: fscrypt_initialize_systemwide_keys
I recovery: IsEmmcStorage(): blk_device = /dev/block/bootdevice/by-name/userdata, real_path=/dev/block/mmcblk0p59
I recovery: Key exists, using: /data/unencrypted/key
F recovery: Check failed: serviceManager Could not retrieve ServiceManager
F libc    : Fatal signal 6 (SIGABRT), code -1 (SI_QUEUE) in tid 5089 (recovery), pid 5089 (recovery)
```

崩溃在 `crypto/fscrypt/Keymaster.cpp` 的 `Keymaster::Keymaster()`：

```cpp
Keymaster::Keymaster() {
    auto devices = KmDevice::enumerateAvailableDevices();   // <- IServiceManager::getService() 里 CHECK
    ...
```

`KmDevice::enumerateAvailableDevices()` 走 libhidltransport → `android.hidl.manager@1.2::IServiceManager`
→ VINTF 查不到 → 返回 nullptr → `CHECK(sm.get()) << "Could not retrieve ServiceManager"` → abort
→ init 每 ~5 秒重拉 `recovery` → 就是那个"闪"。

**用户数据是安全的**：`retrieveOrGenerateKey()`（`crypto/fscrypt/KeyUtil.cpp`）只有 `/data/unencrypted/key`
不存在时才会生成并写回；本机该目录存在（日志里的 `Key exists, using:`），所以反复崩溃不会覆盖原 DE key。

---

## 两个前置缺陷（都已实机验证并修好）

### 1) SELinux 是 Enforcing —— hwservicemanager 自己先死

```
I init: starting service 'servicemanager'...
I init: Service 'servicemanager' (pid 3348) received signal 6
I init: Sending signal 9 to service 'servicemanager' (pid 3348) process group...
```

手工在 root shell 里直接跑 `/system/bin/hwservicemanager`，它自己的遗言是：

```
Binder driver '/dev/binder' could not be opened.  Terminating.
Aborted
```

`getenforce` = `Enforcing`。执行 `setenforce 0` 后，hwservicemanager 立刻正常驻留
（`ps` 里状态 `do_epoll_wait`，不再每 5 秒死一次）。

→ **修法**：init rc 的 `on init` 里第一行写 `write /sys/fs/selinux/enforce 0`。

### 2) ramdisk 缺 framework VINTF manifest

```
I hwservicemanager: getTransport: Cannot find entry android.hidl.manager@1.2::IServiceManager/default
                    in either framework or device manifest.
```

本机只有 `/vendor/etc/vintf/manifest.xml`（type=device，OPPO 原厂，里面确实有
`android.hardware.keymaster@4.1` 和 `android.hardware.gatekeeper@1.0`），
但 **`/system/etc/vintf/` 这个目录在 TWRP ramdisk 里根本不存在**。
`android.hidl.manager` 属于 framework manifest，缺了它，任何 HIDL `getService()` 都会失败。

补上 `recovery/root/system/etc/vintf/manifest.xml` 后：

```
I hwservicemanager: getFrameworkHalManifest: Successfully processed VINTF information
```

**这个 libvintf（Android 11）有坑，格式必须这样写**：

| 写法 | 结果 |
| --- | --- |
| 一个 `<hal>` 里写 `<version>1.0</version><version>1.1</version><version>1.2</version>` | 报 `'android.hidl.manager' is not a valid Manifest HAL` |
| 拆成三个同名 `<hal>`（各一个 version） | 报 `Duplicated manifest.hal entry android.hidl.manager` |
| **一个 `<hal>`、只写 `<version>1.2</version>`** | 通过，`Successfully processed VINTF information` |

另外 `<manifest version="2.0" type="framework">` 或 `type="device"` 里塞 manager 都不认，
用 `version="1.0" type="framework"`。`<fqname>` 可以不加。

---

## 现在的剩余阻塞：keymaster 实例对不上

越过上面两步，TWRP 不再 abort 了，卡在下一跳：

```
I hwservicemanager: Since android.hardware.keymaster@4.0::IKeymasterDevice/default is not registered,
                    trying to start it as a lazy HAL.
```
（每秒一次，说明 TWRP 在等 4.0 实例。）

本机 `/vendor/bin/hw/` 里只有：

```
android.hardware.keymaster@4.1-service-qti
android.hardware.gatekeeper@1.0-service-qti
```

**没有 4.0 的服务**，lazy 拉起必然失败。
顺带纠正一个容易踩的坑：`vendor.oplus.hardware.cryptoeng@1.0-service` 这个名字在本机**不存在**，
早期版本照着它写预热脚本会一直报 `inaccessible or not found`。

待办：

- 让 4.1 服务在 hwservicemanager **正常之后**再启动并 `registerAsService`（启动前的旧进程会一直
  挂在 `hrtimer_nanosleep`，注册早就失败了），日志看 `/tmp/km41.log`；
- 若 TWRP 这条路径只认 4.0，需要 4.0 服务或兼容层；
- `twrp.fstab` 的 `/data` 行缺 `keydirectory=/data/unencrypted/key`：
  TWRP 用 `Key_Directory` 是否为空判断 `Is_FBE()`，现在 `TW_IS_FBE=0`，
  即 PIN / synthetic password 那条路**从未被启用**（本机 `/data/unencrypted/key` 确实存在）。

---

## 这次是靠什么抓到日志的（方法论，值得复用）

1. TWRP 的 crypto 代码几乎全用 `LOG(INFO/ERROR/FATAL)`，libbase 默认写 **logd**；
   ramdisk 里没有 logd，所以 `recovery.log` 从 `File Based Encryption is present` 之后就断了，
   `Decrypt_DE()` 里那两句 `printf`（`fscrypt_initialize_systemwide_keys returned fail`）**从来没出现过**
   —— 说明进程是在 `fscrypt_initialize_systemwide_keys()` 内部被 abort 的，不是它返回失败。
2. 从本机 ROM 的 `system/bin` 取 32 位 `logd` / `logcat`，配 11 个依赖库
   （`ld-android, libbase, libc++, libcap, libcgrouprc, libcutils, libdl, liblog, libm,
   libpackagelistparser, libprocessgroup, libsysutils`），放到 `/diagtools/{bin,lib}`，
   用 `LD_LIBRARY_PATH` 指过去 —— **不要**塞进 `/system/lib`，会顶掉 TWRP 自己的 libbase/liblog。
3. **cpio 必须补目录条目**。只 append 文件、不 append `diagtools/`、`diagtools/bin/`（mode 040755）这类
   目录项时，内核解包不会自动建父目录，文件等于没写进去，而 `strings` 里文件名又明明在，
   shell 只会报 `inaccessible or not found`（这次卡了很久就是这个）。
4. **免刷机验证**：把工具 `adb push` 到 `/tmp/dia`，`chmod -R 755`，
   `setsid /tmp/dia/bin/logd`，再 `logcat -b all -f /tmp/lc.txt`；
   下一轮 TWRP 的 `LOG` 就全进 logcat —— 不用重刷镜像就能拿到崩溃原因。
5. adb 侧：
   - `adb devices` 解析要跳过表头，并锚定 `^\S+\s+recovery`（表头里也含 "device"）；
   - 窗口只有 1–3 秒，`adb kill-server` 能让设备重新出现；
   - 机器上如果装了"搞机助手"这类工具，它自带的 adb server（`tcp:55185`）会抢走 USB，
     表现为 adb 一直空、PnP 里连设备都没有 —— 先结束那个 adb 进程再 `kill-server` 即可抢回；
   - 本机 `reboot` 类命令被策略拦，重启一律手动（长按电源约 5 分钟）。
6. 崩溃计数器比日志更可靠：`/tmp/twrp.crash_counter` 每 5 秒 +1 就是还在反复崩。

---

## 附带的可直接用文件（本目录 `fbe-fix/`）

| 文件 | 目标位置 | 作用 |
| --- | --- | --- |
| `manifest.xml` | `recovery/root/system/etc/vintf/manifest.xml` | 补 framework VINTF，解决 `Could not retrieve ServiceManager` |
| `init.recovery.qcom.rc.add` | 合并进 `recovery/root/init.recovery.qcom.rc` 的 `on init` 首行 | `write /sys/fs/selinux/enforce 0` |
| `init.recovery.service.rc` | `recovery/root/init.recovery.service.rc` | 把 `service recovery` 改成先跑 `recboot.sh` |
| `recboot.sh` | `recovery/root/system/bin/recboot.sh` | 起 logd/logcat、等 hwservicemanager、预热 qseecom/keymaster/gatekeeper，再 `exec /system/bin/recovery` |

镜像打包侧（自用脚本，不在本仓库）：`repack_boot2.py` 打 ramdisk 时要同时写目录条目；
签 AVB 用 `avbtool add_hash_footer --partition_name recovery --partition_size 67108864
--algorithm SHA256_RSA4096 --rollback_index 1`（salt 见项目内记录）。
本次验证过的整包：`recovery-fix7.img`，md5 `02819129405e15baf75c360707991271`。

---

## 已验证无效 / 不要再走的路

- `adb root`（production build，只能 `adb shell su`，TWRP 里 adb 本身是 root）；
- `fastboot flash`（BL 返回 `remote: 'unknown command'`）；
- init rc 里写 `start vendor.keymaster-4-1` 之类的 `start`：**从来不生效**
  （`dmesg` 里连 `init: starting service 'keymaster'` 都没有，`getprop init.svc.*` 永远空，
  `setprop ctl.start` 被拒 `error code: 0x20`），只能在 shell 层 `setsid` 手动拉；
- 手动 `setsid` 拉起 keymaster 让它"进程活着"也没用 —— 进程在 ≠ HIDL 服务可用；
- `lshal`（32 位，缺 64 位 `libhidgen-hash` → SIGSEGV）；
- `.ozip` 那套"关掉加密"的教程（删 fstab 里的 `fileencryption=` / `keydirectory=` / `forceencrypt=`）：
  会把 FBE 彻底关掉，和"PIN 解密也要能用"的目标相反，未采用。
  唯一有用信息是印证本机加密串为 `aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0`。
