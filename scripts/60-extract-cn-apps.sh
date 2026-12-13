#!/system/bin/sh
# 60-extract-cn-apps.sh —— 从国行固件镜像里挂载并提取 APK（需要 root）
#
# 前置:
#   payload_dumper.exe --out out --partitions my_stock,my_heytap,my_product,system_ext payload.bin
#   adb push out/my_stock.img /data/local/tmp/cn17/
#   adb push scripts/60-extract-cn-apps.sh /data/local/tmp/
#
# 用法:
#   adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh list'"                # 列出 del-app 清单
#   adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh extract Health'"     # 提取并安装
#   adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh cleanup'"            # 卸载挂载点并删镜像

BASE=/data/local/tmp/cn17
MNT=$BASE/mnt
CMD="${1:-list}"
NAME="${2:-}"

mount_all() {
  mkdir -p "$MNT"
  mounted=0
  for img in "$BASE"/*.img; do
    [ -f "$img" ] || continue
    if mount -t erofs -o loop,ro "$img" "$MNT" 2>/dev/null; then
      echo "mounted: $img"
      mounted=1
      break
    fi
  done
  [ "$mounted" = "1" ] || echo "挂载失败：确认镜像是 erofs 且内核支持（mount -t erofs -o loop,ro）"
}

install_apk() {
  apk="$1"
  tmp="$BASE/_tmp.apk"
  cp "$apk" "$tmp" || return 1
  chmod 644 "$tmp"
  res=$(pm install -r -g --bypass-low-target-sdk-block "$tmp" 2>&1 | tail -1)
  rm -f "$tmp"
  echo "install: $res"
}

case "$CMD" in
  list)
    mount_all
    echo "=== del-app（国行可卸载应用）==="
    for d in "$MNT"/del-app/*/; do
      n=$(basename "$d")
      a=$(ls "$d"*.apk 2>/dev/null | head -1)
      [ -n "$a" ] && printf "  %-26s %10s bytes\n" "$n" "$(stat -c %s "$a")"
    done
    echo ""
    echo "=== 全部 health/browser/assistant 相关 apk ==="
    find "$MNT" -iname "*ealth*.apk" -o -iname "*rowser*.apk" -o -iname "*ssistant*.apk" 2>/dev/null | head -20
    ;;

  extract)
    [ -z "$NAME" ] && { echo "用法: $0 extract <del-app 目录名，如 Health>"; exit 1; }
    mount_all
    apk=$(ls "$MNT"/del-app/"$NAME"/*.apk 2>/dev/null | head -1)
    [ -z "$apk" ] && apk=$(find "$MNT" -iname "*$NAME*.apk" 2>/dev/null | head -1)
    [ -z "$apk" ] && { echo "没找到 $NAME 的 APK"; exit 1; }
    echo "找到: $apk"
    install_apk "$apk"
    ;;

  cleanup)
    umount -l "$MNT" 2>/dev/null || umount "$MNT" 2>/dev/null
    rm -rf "$MNT"
    echo "已卸载挂载点。镜像仍在 $BASE（要腾空间请手工 rm -f $BASE/*.img）"
    df -h /data | tail -1
    ;;

  *)
    echo "用法: $0 {list|extract <name>|cleanup}"
    ;;
esac
