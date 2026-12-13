#!/system/bin/sh
# 51-ads-off.sh —— 关闭 OPPO/系统级广告与推荐（不需要 root）
#
# 用法: adb shell "sh /sdcard/51-ads-off.sh"
#   （或 adb push 后执行）

set -e
echo "=== 关闭广告/推荐开关 ==="

put() {
  echo "  $1 = $2"
  settings put "$1" "$2" 2>/dev/null || echo "    (需要 root 才能改 $1)"
}

# 限制广告跟踪
put secure limit_ad_tracking 1
put global limit_ad_tracking 1

# OPPO: 上传 APK 样本
put secure upload_apk_enable 0

# 负一屏
put secure assistant_screen_type 0
put secure assistant_screen_type_left_enable 0

# 初始化个性化
put secure user_setup_personalization_state 0

# Google 网络推荐
put global network_recommendations_enabled 0

echo ""
echo "=== 复查 ==="
for k in "secure limit_ad_tracking" "secure upload_apk_enable" "secure assistant_screen_type"; do
  echo "  $k = $(settings get $k 2>/dev/null)"
done

echo ""
echo "还需要手动关的（adb 改不了）:"
echo "  设置 → 隐私 → 广告与隐私 → 关闭个性化广告推荐 + 重置广告 ID"
echo "  各系统 App 内（天气/日历/手机管家）的「推荐」开关"
