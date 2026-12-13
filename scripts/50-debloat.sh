#!/system/bin/sh
# 50-debloat.sh —— 卸载/禁用预装与广告类应用（需要 root）
#
# 用法:
#   adb push scripts/50-debloat.sh /data/local/tmp/
#   adb shell "su -c 'sh /data/local/tmp/50-debloat.sh'"            # 按内置清单执行
#   adb shell "su -c 'sh /data/local/tmp/50-debloat.sh restore'"    # 全部恢复
#
# 判定:
#   pm uninstall --user 0 <pkg> → Success      = 干净卸载，可 install-existing 恢复
#   → 失败则 pm disable <pkg>（root）           = 禁用
#   两者都失败 → 受保护组件，跳过并记录

MODE="${1:-apply}"
LOG=/data/local/tmp/debloat.log
: > "$LOG"

PKGS="
com.coloros.phonemanager
com.oplus.safecenter
com.oplus.securityguard
com.coloros.assistantscreen
com.heytap.browser
com.heytap.market
com.coloros.video
com.heytap.music
com.heytap.pictorial
com.oplus.member
com.coloros.karaoke
com.oplus.games
com.google.android.videos
com.coloros.operationManual
com.oplus.engineercamera
com.oplus.bttestmode
com.oplus.nfcengineertest
com.oplus.engineernetwork
"

echo "=== before: $(pm list packages | wc -l) packages ===" | tee -a "$LOG"

if [ "$MODE" = "restore" ]; then
  for p in $PKGS; do
    out=$(cmd package install-existing "$p" --user 0 2>&1)
    echo "$p -> $out" | tee -a "$LOG"
  done
  echo "=== after: $(pm list packages | wc -l) packages ===" | tee -a "$LOG"
  exit 0
fi

for p in $PKGS; do
  out=$(pm uninstall --user 0 "$p" 2>&1)
  case "$out" in
    Success)
      echo "$p -> uninstalled" | tee -a "$LOG"
      ;;
    *)
      out2=$(pm disable "$p" 2>&1)
      case "$out2" in
        *"new state"*|*Success*|*disabled*)
          echo "$p -> disabled (uninstall said: $out)" | tee -a "$LOG" ;;
        *)
          echo "$p -> SKIP (uninstall: $out | disable: $out2)" | tee -a "$LOG" ;;
      esac
      ;;
  esac
done

echo "=== after: $(pm list packages | wc -l) packages ===" | tee -a "$LOG"
echo "=== disabled list ===" | tee -a "$LOG"
pm list packages -d 2>&1 | tee -a "$LOG"
