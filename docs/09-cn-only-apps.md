# 09 · 跨区后装"原区域独有"的应用

> 场景：刷了国际版固件，需要装只有国行固件里才有的应用（如 OPPO健康 / 快捷指令 / 家人守护）。
> 同时解决两大类安装障碍：**区域目录限制** 和 **低 targetSdk 拦截**。

## 1. 三个障碍，三种解法

| 障碍 | 现象 | 解法 |
|---|---|---|
| 区域目录 | Play 商店搜不到国内银行/生活类 App | 装国内应用商店，或从官网/固件提取 APK |
| 低 targetSdk | 「已屏蔽不安全的应用（针对旧版 Android 开发）」 | `adb install --bypass-low-target-sdk-block` |
| 系统应用被卸 | 新区域的固件里根本没有这个包 | 从**原区域固件**里提取 APK 再装 |

## 2. 从固件里提取原区域应用（最可靠）

### 2.1 原理

国际版固件只带国际版预装；国行应用藏在国行固件的**可卸载分区**里：
`my_stock / my_heytap / my_product / system_ext` 这几个 erofs 镜像的
`del-app/`（可卸载）、`app/`、`priv-app/` 目录。

### 2.2 流程

```powershell
# 1) 从固件 zip 里取 payload.bin
# 2) 解出需要的分区（只要几个，不是全部）
payload_dumper.exe --out out\ --partitions my_stock,my_heytap,my_product,system_ext payload.bin

# 3) 推到手机（erofs 在 Windows 上不好读，手机上挂载最省事）
adb push out\my_stock.img /data/local/tmp/cn17/
```

```bash
# 4) 手机上挂载（需要 root）
su -c 'mkdir -p /data/local/tmp/cn17/mnt'
su -c 'mount -t erofs -o loop,ro /data/local/tmp/cn17/my_stock.img /data/local/tmp/cn17/mnt'
su -c 'ls /data/local/tmp/cn17/mnt'              # app  priv-app  del-app  ...
su -c 'ls /data/local/tmp/cn17/mnt/del-app'      # 可卸载应用清单

# 5) 找目标 APK
su -c 'find /data/local/tmp/cn17/mnt -iname "*health*.apk"'

# 6) 复制出来并安装
su -c 'cp /data/local/tmp/cn17/mnt/del-app/Health/Health.apk /data/local/tmp/cn17/'
su -c 'pm install -r -g --bypass-low-target-sdk-block /data/local/tmp/cn17/Health.apk'

# 7) 卸载挂载点、清理镜像
su -c 'umount /data/local/tmp/cn17/mnt'
adb shell "rm -f /data/local/tmp/cn17/*.img"
```

### 2.3 常见 CN 应用与包名

见 `data/cn-apps-map.md`。几个高频的：

| 应用 | del-app 目录 | 真实包名 |
|---|---|---|
| OPPO健康（手表配对必需） | `Health` | `com.heytap.health` |
| 快捷指令 | `Shortcuts` | `com.coloros.shortcuts` |
| 家人守护 | `FamilyGuard` | `com.coloros.familyguard` |
| 邮件 | `OplusEmail` | `com.android.email` |
| 文档阅读 | `OplusDocumentsReader` | `andes.oplus.documentsreader` |
| 呼吸训练 | `OPBreathMode` | `com.oneplus.brickmode` |
| 翻译 | `OppoTranslation` | `com.coloros.translate` |

## 3. 破解「已屏蔽不安全的应用」

系统级限制，**UI 里没有"仍然安装"**。唯一解法：拿到 APK 文件，用 adb 带参数安装。

### 3.1 如果 APK 已经在手上

```powershell
adb install --bypass-low-target-sdk-block -r -g app.apk
```

### 3.2 如果 APK 只在商店里（点安装被拦）

被拦时，APK 其实已经下载落地了，在这个临时会话目录：

```
/data/app/vmdl<sessionId>.tmp/base.apk
```

抓出来再装：

```bash
su -c 'ls -lt /data/app/vmdl*.tmp/base.apk | head'
su -c 'cp /data/app/vmdl<id>.tmp/base.apk /data/local/tmp/_blk.apk'
su -c 'pm install-abandon <id>'
su -c 'pm install --bypass-low-target-sdk-block -r -g /data/local/tmp/_blk.apk'
```

脚本：`scripts/61-install-blocked.sh`（自动扫描所有 staged 会话）。

### 3.3 别忘了关掉安装校验

```bash
su -c 'settings put global verifier_verify_adb_installs 0'
su -c 'settings put global package_verifier_enable 0'
```

否则会出现 `INSTALL_FAILED_VERIFICATION_FAILURE: Install not allowed`。

## 4. 装国内应用商店（可选）

如果只是想要区域目录，装一个国内商店比逐个找 APK 省事：

- 腾讯应用宝（`com.tencent.android.qqdownloader`）
- OPPO 应用市场（`com.heytap.market`，国际版 ROM 里可能被卸，可 `install-existing` 恢复）

**注意**：国内商店自己也会推广告和自动更新，装完要关通知/自启动。

## 5. 验证

```bash
pm list packages | grep <包名>
adb shell "monkey -p <包名> -c android.intent.category.LAUNCHER 1"
dumpsys window | grep mCurrentFocus      # 确认 app 起来了
```

## 6. 坑

| 症状 | 原因 | 解法 |
|---|---|---|
| `INSTALL_FAILED_DUPLICATE_PERMISSION` | 两个包声明了同一个 permission（如两个主题商店） | 只能留一个，先卸旧的 |
| `INSTALL_FAILED_VERIFICATION_FAILURE` | 系统安装校验 | 见 §3.3 |
| `INSTALL_PARSE_FAILED_NOT_APK` | 下载到的是 HTML 错误页不是 APK | 检查文件头是不是 `PK` |
| 装上但闪退 | 依赖区域服务/框架 | 无解，换替代品 |
| `mount: Invalid argument`（erofs） | 内核不支持或镜像损坏 | 用 `mount -t erofs -o loop,ro` 并确认镜像大小与 payload 一致 |
