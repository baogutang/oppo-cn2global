# 08 · 去膨胀 + 关广告

> 目标：把系统里推广告、占资源的预装应用清掉，同时不破坏系统功能。
> **不需要解锁**；但**卸载系统级应用需要 root**（普通 adb 会被 `MANAGE_USERS` 权限拒绝）。

## 1. 先搞清三类应用

| 类型 | 例子 | 普通 adb | root |
|---|---|---|---|
| 第三方应用 | 用户自己装的 | `pm uninstall --user 0` ✅ | ✅ |
| 可卸载系统应用 | `com.heytap.browser` | `pm uninstall --user 0` 多数失败 | ✅ 成功 |
| 受保护系统应用 | `com.coloros.assistantscreen` | `SecurityException` | ✅ 成功 |
| 核心组件 | `com.android.systemui` | 任何方式都不要动 | ❌ |

**判定方法**：

```bash
pm uninstall --user 0 <pkg>       # 返回 Success 就是干净卸载（可 install-existing 恢复）
pm disable <pkg>                  # root 下禁用（不可恢复的卸载的替代）
cmd package install-existing <pkg> # 恢复
```

**两种"删不掉"的典型报错**（别和"权限不足"混为一谈）：

```
java.lang.SecurityException: ... requires android.permission.MANAGE_USERS
```
→ `pm hide` 需要系统权限。改用 root 下的 `pm disable`。

```
DELETE_FAILED_INTERNAL_ERROR
```
→ `pm uninstall --user 0` 对受保护组件无效。改用 root 下的 `pm disable`，
  或（确认无害后）`pm uninstall --user 0` 前先 `am force-stop` 它的所有进程。

## 2. 安全卸载清单（本项目实测）

```bash
su -c 'sh scripts/50-debloat.sh'
```

内容见 `data/debloat-list.txt`，默认包含：

```
com.coloros.phonemanager      手机管家
com.oplus.safecenter          安全中心
com.oplus.securityguard       安全防护
com.coloros.assistantscreen   负一屏
com.heytap.browser            浏览器
com.heytap.market             应用市场
com.coloros.video             视频
com.heytap.music              音乐
com.heytap.pictorial          锁屏画报（广告）
com.oplus.member              会员中心
com.coloros.karaoke           K 歌
com.oplus.games               游戏中心
com.google.android.videos     Play 影视
com.coloros.operationManual   使用说明
com.oplus.engineercamera      工程相机
com.oplus.bttestmode          BT 测试
com.oplus.nfcengineertest     NFC 工程
com.oplus.engineernetwork     工程网络
```

**注意**：
- 卸载「手机管家/安全中心」后，部分权限管理界面会缺失，但系统仍工作；
- 卸载「应用市场」后想再装国内 App，需要另装商店（详见 docs/09）。

## 3. 广告与隐私开关（不需要 root，adb 直接改）

```bash
# 限制广告跟踪
settings put secure limit_ad_tracking 1
settings put global limit_ad_tracking 1

# OPPO 特有的"上传 APK 样本"
settings put secure upload_apk_enable 0

# 负一屏
settings put secure assistant_screen_type 0
settings put secure assistant_screen_type_left_enable 0

# 初始化个性化
settings put secure user_setup_personalization_state 0
```

验证：

```bash
settings get secure limit_ad_tracking      # 1
settings get secure upload_apk_enable      # 0
```

**已知关不掉的**（需要 UI 或厂商服务端，adb 改不了）：

| 项目 | 说明 |
|---|---|
| `com.oplus.customize.coreapp` | 多数国际版默认已禁用；国内版需 root 禁用 |
| 应用市场推送通知 | 卸载商店或关通知权限 |
| 部分系统 App 内的"推荐" | 只能在各自设置里关 |

## 4. 通知类清理

```bash
# 关掉指定包的通知（不需要 root）
cmd notification set_dnd off
# 精确到包：进 设置 → 应用 → 通知 手动关，或用 appops
appops set <pkg> POST_NOTIFICATION ignore
```

## 5. 权限与后台

```bash
# 禁止后台运行（部分 ROM 支持）
am set-standby-bucket <pkg> restricted
# 查看电池优化白名单
dumpsys deviceidle whitelist
```

## 6. 验证系统还正常

卸载完立刻检查：

```bash
adb shell "am start -a android.intent.action.MAIN -c android.intent.category.HOME"
adb shell "dumpsys window | grep mCurrentFocus"     # 应回到桌面
adb shell "pm list packages | wc -l"                 # 记录数量变化
```

若出现异常（桌面崩、设置打不开），把可疑包装回来：

```bash
su -c 'cmd package install-existing com.xxx'
```

## 7. 恢复一切

```bash
# 全量恢复被卸载的系统应用
for p in $(cat data/debloat-list.txt); do su -c "cmd package install-existing $p"; done
```
