#!/system/bin/sh
# TWRP /data 解密自检（OPPO Watch OWW261 / OWW231 / OWW261 通用）
# 在 TWRP 终端里直接跑：twrp-crypto-check.sh
# 输出同时写一份到 /tmp/crypto-check.log，方便 adb pull。

OUT=/tmp/crypto-check.log
: > "$OUT"
say() { echo "$*" | tee -a "$OUT"; }
sec() { echo "" | tee -a "$OUT"; echo "===== $* =====" | tee -a "$OUT"; }

sec "crypto 属性"
for p in ro.crypto.state ro.crypto.type ro.crypto.fs_crypto_blkdev \
         twrp.decrypt.done twrp.mount_to_decrypt fbe.contents fbe.filenames; do
    say "$p = $(getprop $p)"
done

sec "加密类型判定"
if [ -e /metadata/vold/metadata_encryption/keymaster_key_blob ]; then
    say "警告：发现 metadata 加密 key blob —— 与 fstab 结论矛盾，请回报"
else
    say "无 /metadata/vold/metadata_encryption/keymaster_key_blob -> 不是 metadata 加密（预期）"
fi
if [ -e /data/unencrypted/key/version ]; then
    say "有 /data/unencrypted/key/version -> FBE，按用户口令解 synthetic password"
    cat /data/unencrypted/key/version | tee -a "$OUT"
else
    say "缺 /data/unencrypted/key/version -> 要么 /data 没挂上，要么本来没加密"
fi
for f in /data/system/users/gatekeeper.password.key /data/system/users/0/gatekeeper.password.key \
         /data/system/users/gatekeeper.pattern.key; do
    [ -e "$f" ] && say "存在 $f"
done
[ -e /data/system_de/0/spblob ] && say "存在 /data/system_de/0/spblob（synthetic password）"

sec "/data 挂载情况"
mount | grep -E " /data | /metadata " | tee -a "$OUT"
grep -n "/data" /etc/twrp.fstab 2>/dev/null | tee -a "$OUT"
grep -n "/data" /etc/recovery.fstab 2>/dev/null | tee -a "$OUT"
say "-> 两个 fstab 的 /data 都必须有 fileencryption=；不应出现 metadata_encryption / keydirectory"

sec "keymaster / gatekeeper / weaver 依赖"
ls -l /system/lib/android.hardware.keymaster* /system/lib/android.hardware.gatekeeper* \
      /system/lib/android.hardware.weaver* 2>/dev/null | tee -a "$OUT"
for bin in /vendor/bin/hw/android.hardware.keymaster@4.1-service-qti \
           /vendor/bin/hw/android.hardware.gatekeeper@1.0-service-qti \
           /vendor/bin/qseecomd; do
    if [ -e "$bin" ]; then
        say "--- ldd $bin （只看 not found）"
        ldd "$bin" 2>&1 | grep -i "not found" | tee -a "$OUT"
    else
        say "缺 $bin"
    fi
done
say "（每出现一行 not found 就是一条断链，把对应 32 位 .so 补进 prebuilt/ 即可）"

sec "keystore"
ls -l /system/bin/keystore 2>/dev/null | tee -a "$OUT"
say "init.svc.keystore = $(getprop init.svc.keystore)"
ls -l /system/lib/libkeystore_binder.so /system/lib/libkeystore_aidl.so 2>/dev/null | tee -a "$OUT"

sec "服务状态"
for s in vendor.qseecomd qseecom-service vendor.keymaster-4-1 gatekeeper-1-0 keystore adbd; do
    say "init.svc.$s = $(getprop init.svc.$s)"
done

sec "recovery.log 关键行"
grep -nE "FBE|fbe\.|gatekeeper|keystore|keymaster|synthetic|decrypt|CANNOT LINK|Starting TWRP|footer" \
     /tmp/recovery.log 2>/dev/null | tail -40 | tee -a "$OUT"

sec "GUI 初始化次数（= 黑屏次数，>1 说明恢复程序在重启）"
say "Starting TWRP 出现 $(grep -c 'Starting TWRP' /tmp/recovery.log 2>/dev/null) 次"
say "framebuffer: 出现 $(grep -c 'framebuffer:' /tmp/recovery.log 2>/dev/null) 次"

echo "" | tee -a "$OUT"
echo "已写入 $OUT" | tee -a "$OUT"
