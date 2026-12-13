# 12 · APK 从哪里来（实测可用/不可用清单）

> 跨区后最常见的卡点：**区域商店没有国内应用**，第三方 APK 站又被反爬挡住。
> 这篇是实测记录，省得别人一个个撞。

## 1. 实测结果表

| 渠道 | 端点示例 | 实测结果 | 能不能用 |
|---|---|---|---|
| Google Play | `play.google.com` | 正常，但**只有本区域目录** | ✅ 国际应用 |
| OPPO 应用市场（国际版 ROM 自带） | `com.heytap.market` | 按区域给目录，国内应用缺失 | ⚠️ 部分 |
| 腾讯应用宝 | `sj.qq.com` / `com.tencent.android.qqdownloader` | 页面可达；**直链需带 Referer**；APK 本体在 `imtt2.dd.qq.com` | ✅ 国内应用 |
| 华为应用市场 | `appgallery.huawei.com` | 页面 200，直链需登录态 | ⚠️ |
| 小米商店 | `app.mi.com` | 页面 200；`/download/<pkg>` 返回 **HTML 而非 APK** | ❌ |
| 豌豆荚 | `wandoujia.com` | 详情页 200；下载端点 404 | ❌ |
| APKPure | `apkpure.com` / `d.apkpure.com` | 410 / 404 / 页面标题 `Error` | ❌ |
| APKMirror | `apkmirror.com` | 403 Cloudflare | ❌ |
| APKCombo | `apkcombo.app` | 000 拦截 | ❌ |
| APKFab | `apkfab.com` | 403 | ❌ |
| 酷安 | `api.coolapk.com` | 403 | ❌ |
| **Aptoide** | `ws75.aptoide.com/api/7/...` | **公开 API，直接给 APK 直链** | ✅ 首选 |
| 厂商固件内提取 | `del-app/` 目录 | 见 docs/09 | ✅ 系统应用首选 |

## 2. Aptoide 公开 API（最省事的批量来源）

搜索：

```bash
curl -s "https://ws75.aptoide.com/api/7/apps/search?query=ios%20launcher&limit=25" \
  | jq '.datalist.list[] | {name, package, size: .file.filesize}'
```

按包名精确取（含直链）：

```bash
curl -s "https://ws75.aptoide.com/api/7/getApp?package_name=com.heytap.health.international" \
  | jq '.nodes.meta.data | {name, path: .file.path, size: .file.filesize}'
```

拿到 `file.path` 后：

```bash
curl -L -o app.apk "<file.path>"
adb install -r -g app.apk
```

**注意**：Aptoide 上 `com.heytap.health`（**国行版** OPPO健康）**没有**，只有国际版
`com.heytap.health.international`。国行版必须从国行固件提取（docs/09）。

## 3. 腾讯应用宝：直链需要 Referer

应用宝页面的 APK 直链形如：

```
http://imtt2.dd.qq.com/sjy.00008/sjy.00004/16891/apk/<HASH>.apk?fsname=<pkg>_<ver>.apk
```

直接 `curl` 会拿到 **987 字节的错误页**。加 `Referer` 才有真身：

```bash
curl -L -H "Referer: https://sj.qq.com/" -o app.apk \
  "http://imtt2.dd.qq.com/sjy.00008/sjy.00004/16891/apk/<HASH>.apk?fsname=xxx.apk"
```

校验：真 APK 文件头是 `PK`（`50 4B 03 04`），大小应是 MB 级。

## 4. 系统应用：永远优先从固件里取

跨区后"少了某个系统 App"时，**不要**去第三方站找同名 APK（版本/签名/依赖都可能不对），
直接从**原区域固件**的 `del-app/` 提取（docs/09），这样：
- 签名是官方；
- 与固件框架版本匹配；
- 不会因为缺 overlay/权限而闪退。

## 5. 装不上时的三个开关

```bash
# 低 targetSdk 拦截
adb install --bypass-low-target-sdk-block -r -g app.apk

# 安装校验
settings put global verifier_verify_adb_installs 0
settings put global package_verifier_enable 0

# 卡死的安装会话
pm install-abandon <sessionId>
```

完整原理与抓取 staged APK 的方法见 docs/09 §3。

## 6. 判断一个 APK 是否"干净"的最低标准

```bash
# 1) 文件头
xxd -l 4 app.apk          # 50 4b 03 04

# 2) 包名与版本（在设备上查，不需要 aapt）
adb install -r app.apk && adb shell "dumpsys package <pkg> | grep -E 'versionName|firstInstallTime|installerPackageName'"

# 3) 签名（有 apksigner 时）
apksigner verify --print-certs app.apk
```

**危险信号**：安装后多了一个你不认识的桌面图标/服务；`installerPackageName` 是某个陌生商店；
权限列表里出现与应用功能无关的 `READ_SMS` / `SYSTEM_ALERT_WINDOW` 组合。
