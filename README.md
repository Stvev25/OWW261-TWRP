# OPPO Watch (OWW261) TWRP 设备树 — 修复版

原始设备树由 twrpdtgen 从 `recovery.img` 生成（本仓库即升级后的版本）。
本版针对实机反馈的问题逐条修好了配置，全部数值来自真机 GPT / super 元数据 /
原厂 `fstab.qcom`，不再使用生成器占位值。

**`/data` 是纯 FBE（fscrypt + wrappedkey_v0），没有 metadata 加密**，所以本版必须编 crypto、必须带 vendor keymaster/gatekeeper/qseecom blobs，并且 `twrp.fstab` / `recovery.fstab` 的 `/data` 必须带全 `fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0`。

**注意不要写 `metadata_encryption=` / `keydirectory=`**：原厂 `fstab.qcom` 里这两项根本不存在（`/metadata` 上只有给 checkpoint 用的 `wrappedkey`），写上等于让 TWRP 去解一层不存在的 dm-default-key，日志会报 `Unable to decrypt metadata encryption`；另外 `keydirectory=` 一旦写了但目录不存在，`Is_FBE` 判定也会跟着错。同理 `TW_CRYPTO_USE_SYSTEM_VOLD` 只对 FDE 有效（走 `/system/bin/vdc cryptfs`），这三台机上开了就是纯副作用。

| 问题 | 根因 | 本版修复 |
| --- | --- | --- |
| 所有分区挂不上 | ① 动态分区没开 `TW_INCLUDE_LOGICAL`，`/dev/block/mapper/*` 根本没建；② fstab 里 logical 分区的设备名写的是 `system` 这种裸名；③ 写了不存在的 `odm`、SD 卡；④ `/dev/block/by-name` 无人创建 | BoardConfig 开 `TW_INCLUDE_LOGICAL`；重写 `twrp.fstab`（`/dev/block/mapper/<name>` + `logical`）；删掉 odm/sdcard；init rc 里显式建 `bootdevice` 与 `by-name` 两个链接 |
| /system、/vendor 报 Invalid argument | 这四个镜像带 ext4 `shared_blocks` 特性，内核只许只读挂载；TWRP 默认按读写挂 → EINVAL | `twrp.fstab` 给四个 logical 分区加 `fsflags=ro`；真实系统在 `/system_root/system`（system-as-root 布局） |
| fastbootd 不正常 | `TW_INCLUDE_FASTBOOTD` 未开，Reboot 菜单没有 Fastboot 入口，TWRP 也不会设 `sys.usb.config=fastboot`；另外 fastbootd 需要 fs_mgr 格式的 `/etc/recovery.fstab` 和 `/dev/block/by-name/super` | 开 `TW_INCLUDE_FASTBOOTD`；`recovery.fstab` 用 fs_mgr 格式（logical 分区 + super）；init rc 建 `by-name` 链接；cmdline 补 `androidboot.dynamic_partitions=true`；进 fastboot 前先清 `sys.usb.ffs.ready`（否则 USB 直接不枚举） |
| 进不了 EDL | `TW_HAS_EDL_MODE` 未开，`tw_edl_mode=0`，主题里 EDL 按钮直接被隐藏 | 开 `TW_HAS_EDL_MODE`（同时开 `TW_HAS_DOWNLOAD_MODE` 给 Download）；提供 `/system/bin/rebootedl.sh` 兜底 |
| adb / MTP 都用不了 | ① ABL 不传 `androidboot.usbcontroller`（abl 里确实没有这一项）→ `ro.boot.usbcontroller` 空 → `sys.usb.controller` 没人设 → TWRP 所有 `write UDC ${sys.usb.controller}` 写空值失败，gadget 从未绑定；② TWRP 自带 `init.recovery.usb.rc` 只有 legacy `android_usb` 写法，没有 `ffs.mtp` 的 configfs 规则，MTP 起不来 | `sys.usb.controller` 在 init rc 里写死为 `4e00000.dwc3`（DT: `dwc3@4e00000`）；`TW_EXCLUDE_DEFAULT_USB_INIT := true` 并换成设备树自己的 configfs USB rc（adb / mtp / mtp,adb / fastboot / sideload 全套） |
| 解密后 TWRP logo 一闪一闪（黑→亮→黑） | 这棵树写了 `TW_NO_SCREEN_TIMEOUT := true`，`gui/blanktimer.cpp` 的 `blank()` 被整段 `#ifndef` 掉，TWRP 自己不会熄屏；全树唯一还能让面板变黑的是 `minuitwrp/graphics_fbdev.cpp` 的 `fbdev_init()` 末尾 `fbdev_blank(true)`→`FB_BLANK_POWERDOWN` 再 `fbdev_blank(false)`，而 `fbdev_init()` 只在 `gui_init()` 里跑 → **黑一次 = 恢复程序重启一次**。触发重启的是 crypto 初始化失败：旧版 fstab 的 `/data` 缺 `fileencryption=`（`Is_FBE` 判不出来、`fbe.contents`/`fbe.filenames` 取不到），TWRP 于是退到 FDE 分支去 `cryptfs_check_footer()`，FBE 设备上必然失败；同时 keymaster HAL 缺 `android.hardware.keymaster@3.0.so` 会 `CANNOT LINK`，服务起不来、keystore 跟着挂 | 两个 fstab 的 `/data` 只带 `fileencryption=`（不带 metadata 相关 flag）；补 keymaster/gatekeeper/qseecomd blobs 与 `prebuilt/system/lib` 下的 `@4.0/@4.1/@gatekeeper@1.0/libion`；删掉无效的 `TW_SCREEN_BLANK_ON_BOOT`；init rc 里建 binderfs 链接并拉起四个 crypto 服务；提供 `twrp-crypto-check.sh` 一键自检 （`grep -c "Starting TWRP" /tmp/recovery.log` 就是黑屏次数）|

详见 `docs/04_修复说明.md`。

## 相对原树的改动

新增：

```
recovery/root/init.recovery.usb.rc
recovery/root/system/etc/twrp.fstab
recovery/root/system/bin/rebootedl.sh
recovery/root/system/bin/twrp-crypto-check.sh   # /data 解密自检，TWRP 终端里直接跑
.github/workflows/build.yml
```

改写：`BoardConfig.mk`（分区尺寸/组名/内核头/TW_* 开关）、`recovery.fstab`、
`init.recovery.qcom.rc`、`AndroidProducts.mk`、`twrp_OWW261.mk`、`device.mk`。

删除：`omni_OWW261.mk`（AndroidProducts 本来也没引用它）。

## 目录结构

```
.
├── BoardConfig.mk                  # 分区尺寸、内核头、TW_* 开关
├── device.mk / twrp_OWW261.mk      # product 配置
├── recovery/root/                  # 整棵树拷进 recovery ramdisk 根
│   ├── init.recovery.qcom.rc       # /dev/block 链接、UDC 名、可执行位兜底
│   ├── init.recovery.usb.rc        # configfs gadget：adb / mtp,adb / fastboot / sideload
│   ├── system/etc/twrp.fstab       # TWRP 挂载表（v2 格式）
│   ├── system/etc/recovery.fstab   # init + fastbootd 用（fs_mgr 格式）
│   └── system/bin/
│       ├── rebootedl.sh
│       ├── twrp-crypto-check.sh  # /data 解密自检（TWRP 终端里直接跑）
│       └── postrecoveryboot.sh   # 启动后 hook，把 recovery.log 落到 /cache
├── prebuilt/                       # 原机 zImage / dtb / recovery_dtbo + crypto blobs
├── docs/                           # 镜像解析证据 + 修复说明
└── .github/workflows/build.yml     # TWRP 11 minimal manifest 云编译
```

## 编译

推到 GitHub 后跑 **Build TWRP (OWW261)** 工作流，产物是
`out/target/product/OWW261/recovery.img`。

分支用 **twrp-11**：你之前能开机的那版就是 `twrp_OWW261-eng 11 RQ1A.210205.004`，
12.1 在这台机器上会卡在 TWRP 启动画面。

```bash
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-11
repo sync -j8
mkdir -p device/oppo && cp -a <本仓库> device/oppo/OWW261
source build/envsetup.sh && lunch twrp_OWW261-eng && m recoveryimage
```

> 用的是 mkbootimg 直出（header v2 + dtb + recovery_dtbo，地址与原厂一致），
> 不需要再拿 stock 头二次打包。

## 刷入 / 覆盖官方 recovery

**首次从系统刷入：**

```sh
adb push recovery.img /tmp/
adb shell dd if=/tmp/recovery.img of=/dev/block/bootdevice/by-name/recovery
adb reboot recovery
```

（TWRP 的 adbd 默认就是 root，不需要 su。）

**已在 TWRP 里永久覆盖官方 recovery（推荐）：**

1. 把编译好的 `recovery.img` 推到设备：`adb push recovery.img /tmp/`
2. 本树不再提供覆盖官方 recovery 的脚本/入口（按需求已移除）
3. 也可图形界面：Install → Install Image → 选 recovery.img → 选 Recovery 分区 → 滑动刷入

回滚原厂 recovery：用 OFP 里的 `recovery.img` 走 fastboot / EDL + GeekFlashTool。

## 菜单项没出现时的替代入口

* EDL：TWRP 终端里执行 `rebootedl.sh`，或 PC 上 `adb reboot edl`。
* fastbootd：PC 上 `adb reboot fastboot`（写入 boot-fastboot BCB，ABL 会带 `--fastboot` 启动 recovery）。
* 挂载：TWRP 终端里 `ls /dev/block/mapper` 看 dm 设备是否建出来。

## 仍需实机确认

1. **触摸**：`TW_INPUT_BLACKLIST := "hbtp_vm"` 沿用原树，若触摸无响应需 `getevent -p` 换设备名。
2. **亮度**：`TW_BRIGHTNESS_PATH` 用的是 `/sys/class/backlight/panel0-backlight/brightness`，
   与 stock init 写的路径一致。

## 2026-12-17 更新：/data FBE 解密崩溃已定位

实机抓日志确认，反复重启（SIGABRT）的根因不是 fscrypt：

1. SELinux 是 Enforcing，`hwservicemanager` 打不开 `/dev/binder` 自己先 abort；
2. ramdisk 缺 framework VINTF manifest（`/system/etc/vintf/manifest.xml`），
   libhidltransport 找不到 `android.hidl.manager@1.2`，TWRP 的 `Keymaster()`
   `CHECK` 失败直接 `SIGABRT`。

修好这两条后 TWRP 不再崩，当前卡在 `keymaster@4.0` 实例注册（本机只有 4.1 服务）。
完整证据、抓日志方法、可复用文件见 `docs/` 下的 FBE 文档与 `docs/fbe-fix/`。
