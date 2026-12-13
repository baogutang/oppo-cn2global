#!/system/bin/sh
# 41-restore-appdata.sh —— 从 data_data.tar 里恢复【单个包】的私有数据
#
# 用法（先 adb push 到设备，用 root 跑）:
#   adb push data_data.tar /data/local/tmp/data_data.tar
#   adb push scripts/41-restore-appdata.sh /data/local/tmp/
#   adb shell "su -c 'sh /data/local/tmp/41-restore-appdata.sh com.tencent.mm'"
#
# 关键点（都是踩过的坑）:
#   1. 必须【先安装 App】，uid 才是有效的
#   2. 必须 chown 到新 uid（tar 里是旧 uid）
#   3. 必须 chcon 到【该 app 目录自己的标签】（含 MLS 类别 cXXX）
#      绝对不要用 restorecon -F —— 它会把类别抹成 s0，app 永久读不到数据
#   4. 用 mv 而不是 rm -rf 挪走旧目录（rm 可能报 Directory not empty）
#   5. cp -a src/. dst/ 末尾的点必须写，否则会嵌套一层

PKG="${1:-}"
TAR="${2:-/data/local/tmp/data_data.tar}"

if [ -z "$PKG" ]; then
  echo "用法: sh $0 <package> [tar路径]"
  exit 1
fi
if [ ! -f "$TAR" ]; then
  echo "找不到 $TAR"
  exit 1
fi

SRC="data/data/$PKG"
D="/data/data/$PKG"
LOG="/data/local/tmp/restore_${PKG}.log"
: > "$LOG"

echo "=== restore $PKG ===" | tee -a "$LOG"

# 1) 必须已安装
UID_LINE=$(pm list packages -U | grep -m1 "package:$PKG ")
if [ -z "$UID_LINE" ]; then
  echo "包未安装: $PKG —— 先装 App 再恢复数据" | tee -a "$LOG"
  exit 1
fi
APPUID=$(echo "$UID_LINE" | sed 's/.*uid://' | tr -d '\r')
echo "uid = $APPUID" | tee -a "$LOG"

# 2) 停进程
am force-stop "$PKG" 2>>"$LOG"
sleep 1

# 3) 从 tar 里只解这一个包
mkdir -p /data/local/tmp/restore
cd /data/local/tmp/restore || exit 1
if [ ! -d "/data/local/tmp/restore/$SRC" ]; then
  echo "从 tar 解出 $SRC ..." | tee -a "$LOG"
  tar -xf "$TAR" "$SRC" >>"$LOG" 2>&1
  echo "extract rc=$?" | tee -a "$LOG"
fi
if [ ! -d "/data/local/tmp/restore/$SRC" ]; then
  echo "tar 里没有 $SRC" | tee -a "$LOG"
  exit 1
fi

# 4) 挪走新系统的空目录（用 mv，不用 rm）
rm -rf "/data/local/tmp/${PKG}_new"
mv "$D" "/data/local/tmp/${PKG}_new" >>"$LOG" 2>&1
mkdir -p "$D"
chown "$APPUID:$APPUID" "$D"
chmod 700 "$D"

# 5) 拷贝内容（注意 /.)
cp -a "/data/local/tmp/restore/$SRC/." "$D"/ >>"$LOG" 2>&1
echo "cp rc=$?" | tee -a "$LOG"

# 6) uid
chown -R "$APPUID:$APPUID" "$D" >>"$LOG" 2>&1
echo "chown rc=$?" | tee -a "$LOG"

# 7) SELinux：以目录自身标签为模板（含 MLS 类别）
CTX=$(ls -Zd "$D" 2>/dev/null | awk '{print $1}')
if [ -n "$CTX" ]; then
  chcon -R "$CTX" "$D" >>"$LOG" 2>&1
  echo "chcon -> $CTX  rc=$?" | tee -a "$LOG"
else
  echo "拿不到目录标签，跳过 chcon（危险）" | tee -a "$LOG"
fi

# 8) 验证
echo "--- verify ---" | tee -a "$LOG"
ls -Zd "$D" | tee -a "$LOG"
du -sm "$D" 2>/dev/null | tee -a "$LOG"
echo "抽样文件标签（应与目录一致）:" | tee -a "$LOG"
find "$D" -maxdepth 2 -name "*.db" 2>/dev/null | head -3 | while read -r f; do ls -Z "$f"; done | tee -a "$LOG"

echo "" | tee -a "$LOG"
echo "完成。启动 App 观察是否崩溃；若崩溃看 docs/10 的 D3。" | tee -a "$LOG"
