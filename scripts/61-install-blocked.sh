#!/system/bin/sh
# 61-install-blocked.sh —— 破解「已屏蔽不安全的应用（针对旧版 Android 开发）」
#
# 原理: Android 14+ 拒绝低 targetSdk 的应用。商店里点安装被拦时，
#       APK 其实已经落到 /data/app/vmdl<id>.tmp/base.apk。
#       抓出来用 --bypass-low-target-sdk-block 装即可。
#
# 用法:
#   adb push scripts/61-install-blocked.sh /data/local/tmp/
#   # 先在商店里点一次「安装」（哪怕报错），然后:
#   adb shell "su -c 'sh /data/local/tmp/61-install-blocked.sh'"

LOG=/data/local/tmp/install_blocked.log
: > "$LOG"
echo "=== $(date) ===" | tee -a "$LOG"

# 先关安装校验，否则会出现 INSTALL_FAILED_VERIFICATION_FAILURE
settings put global verifier_verify_adb_installs 0 2>/dev/null
settings put global package_verifier_enable 0 2>/dev/null

found=0
for d in /data/app/vmdl*.tmp; do
  [ -f "$d/base.apk" ] || continue
  found=1
  id=$(basename "$d" .tmp | sed 's/vmdl//')
  echo "--- session $id ---" | tee -a "$LOG"
  ls -l "$d/base.apk" | tee -a "$LOG"

  cp "$d/base.apk" /data/local/tmp/_blk.apk 2>>"$LOG"
  pm install-abandon "$id" >>"$LOG" 2>&1

  out=$(pm install --bypass-low-target-sdk-block -r -g /data/local/tmp/_blk.apk 2>&1 | tail -1)
  echo "install: $out" | tee -a "$LOG"
  rm -f /data/local/tmp/_blk.apk
done

if [ "$found" = "0" ]; then
  echo "没有发现被拦截的安装会话。" | tee -a "$LOG"
  echo "请先在商店/文件管理器里点一次安装（让它把 APK 下载下来），再跑本脚本。" | tee -a "$LOG"
fi

echo "" | tee -a "$LOG"
echo "=== 最近安装的包 ===" | tee -a "$LOG"
ls -lt /data/app/*/*/base.apk 2>/dev/null | head -5 | tee -a "$LOG"
