# 10 「Reboot → System 又自己进 TWRP」

## 机制

Qualcomm ABL 在 `misc` 分区（个别平台叫 `para`）开头存一个 bootloader control block，
里面第一段就是 command 字符串。只要有 `boot-recovery`，每次开机都会进 recovery。

出不去通常只有两种原因：

1. TWRP 启动时的 `clear_bootloader_message()` 没清掉它
   —— 这个函数靠 `/etc/recovery.fstab` 里找到 `/misc` 的块设备，本机不一定命中；
2. 清了，但重启前又被写回去（比如 reboot 脚本自己 `setprop sys.powerctl reboot,recovery`）。

## 本树的处理

- `system/bin/fix-bcb.sh`
  找 `/dev/block/{bootdevice/,}by-name/{misc,para}`，找到就把**前 2048 字节清零**
  （就是 BCB 结构体的大小，和 AOSP 的 clear 等价），前后各打 32 字节十六进制到
  `/tmp/reboot-fix.log`，方便判断到底有没有东西。
- `system/bin/rebootsystem.sh`
  TWRP 的 Reboot → System 会先执行这个脚本（`twrp-functions.cpp` 的 `rb_system` 分支），
  所以这里挂 `fix-bcb.sh`，保证重启前 BCB 是干净的。
- `init.recovery.qcom.rc` 的 `on boot` 里再 `exec` 一次 `fix-bcb.sh`：
  万一上次没清干净、现在已经陷在 TWRP 里，进一次 recovery 就能把状态救回来。
- `twrp-log-saver.sh` 的 `twrp-diag.txt` 新增 misc/para 前 32 字节与 by-name 列表。

## 手动验证（不用刷机）

在 TWRP 终端里：

```sh
sh /system/bin/fix-bcb.sh     # 看输出：cleared / 找不到节点 / 只读
reboot
```

如果这样能进 Android，说明就是这个 BCB 没清；如果不行，需要看 diag 里
by-name 列表里到底有没有 misc。
