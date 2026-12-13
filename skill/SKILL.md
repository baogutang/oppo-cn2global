---
name: oppo-cn2global
description: OPPO/一加 国行机刷国际版固件、解锁、临时 root、跨 ROM 数据迁移、去膨胀的完整 SOP 与脚本索引。触发词：OPPO 刷机 / ColorOS 国际版 / 跨区 / 解锁 BL / root 迁移微信 / 去广告。
description_en: Playbook for converting a CN OPPO/OnePlus unit to international firmware, unlocking the bootloader, temporary root, cross-ROM data migration and debloat.
version: 1.0.0
author: oppo-cn2global
allowed-tools: pwsh,read,write,grep,web_search
---

# OPPO 国行 → 国际版：可复用 SOP（oppo-cn2global）

配套仓库：`D:\projects\oppo-cn2global`（docs/ 10 篇 SOP + scripts/ 可执行脚本 + data/ 数据表）。

## 何时用这个技能

- 用户要把国行 OPPO/一加 刷成国际版（跨区）、升级大版本、或救砖；
- 用户换 ROM 后要迁移 `/sdcard` 与 app 私有数据（微信/游戏存档）；
- 用户要去膨胀、关广告、装原区域独有应用；
- 用户遇到本文档覆盖的报错（见下方"高频坑速查"）。

## 铁律（先读，违反任何一条都可能丢数据）

1. **先备份再动手**：三份 —— `/sdcard` tar、`/data/data` tar、关键分区镜像 + `meta/` 元数据。
2. **ARB 只能升不能降**：跨区前记录版本号，后续只允许刷 `>=` 当前版本。
3. **只刷当前活动槽位**：双槽都刷会 `Not enough space to resize partition`。
4. **跨版本必须格式化 /data**，且要用 **stock recovery** 格式化（fastboot `-w` 只擦不建 FBE 结构 → 开机循环）。
5. **恢复 app 数据前必须先装 App**（uid 按安装时分配）。
6. **绝不对 app 数据用 `restorecon -F`**（会抹掉 MLS 类别 `cXXX` → app 永久读不到自己的数据）。
   正确做法：`CTX=$(ls -Zd /data/data/<pkg> | awk '{print $1}'); chcon -R "$CTX" /data/data/<pkg>`。
7. **不要回锁 bootloader**，除非所有分区都还原成官方签名镜像。

## 执行顺序（每步都有验证点）

```
01 preflight   设备身份/版本/解锁状态/驱动/磁盘/屏幕锁
02 backup      sdcard tar + data_data tar + 分区镜像 + meta
03 unlock      GBL payload（必须与固件版本严格匹配）→ oem-unlock-toggle → flashing unlock
04 root        preload（6.12.58）或 CVE-99491+KSU（6.12.69），失败会 panic 重启
05 flash       Recovery Flasher(sideload) 或 payload 手动刷（只刷活动槽）
06 upgrade     OTA 或全量包；update_engine_client 在 OPPO 上不可靠
07 restore     /sdcard（需解锁屏幕）+ app 数据（uid + chcon）
08 debloat     root 下 pm uninstall --user 0；广告 settings 键
09 cn-apps     从国行固件 del-app 提取 APK；--bypass-low-target-sdk-block
10 trouble     症状→根因→命令
```

## 高频坑速查

| 症状 | 一句话解法 |
|---|---|
| `adb: error: ... Illegal byte sequence` | 设备端 `tar` 再 pull（中文名 bug） |
| `fastboot flashing unlock` → `Unrecognized command` | GBL payload 与固件不匹配 |
| `fastboot devices` 空（几秒回系统） | 用后台常驻 `fastboot flash`，或 `misc=boot-fastboot` |
| `Not enough space to resize partition` | 只刷活动槽；`fastboot delete-logical-partition <p>_b` 腾空间 |
| `adb: sideload connection failed: closed` | 重启 recovery，从 UI 进 sideload |
| 刷完开机循环 | stock recovery 格式化 data |
| `rm -rf /data/data/<pkg>` → `Directory not empty` | 先 `am force-stop`，然后 `mv` 走 |
| `cp -a src dst` 多一层 | 用 `cp -a src/. dst/` |
| app 启动即崩 `Could not open the database in read/write mode` | SELinux MLS 类别错 → `chcon -R <目录标签>` |
| 微信库从 156 MB 变 6 MB | DB key=`md5(imei+uin)[:7]` 不匹配，微信重建空库；保留原始库重来 |
| 微信登录页白屏 | 关境外 VPN/代理，切国内移动数据 |
| 「已屏蔽不安全的应用」 | `adb install --bypass-low-target-sdk-block`；APK 在 `/data/app/vmdl*.tmp/base.apk` |
| `INSTALL_FAILED_VERIFICATION_FAILURE` | `settings put global verifier_verify_adb_installs 0` |
| `INSTALL_FAILED_DUPLICATE_PERMISSION` | 两个包抢同一 permission（如两个主题商店），只能留一个 |
| `PARKED: this boot already holds an anchor` | 每轮 root 尝试之间必须重启 |
| `ERR=symbols_missing:1 ksys_unshare` | 从 GKI `System.map` 补符号到 `ko-syms.txt` |
| 黄字「设备已解锁」 | 只能回锁消除，无本地开关 |

## 脚本调用速查

```powershell
pwsh -File scripts/00-preflight.ps1
pwsh -File scripts/10-backup-sdcard.ps1 -OutDir D:\backup
pwsh -File scripts/11-backup-data.ps1   -OutDir D:\backup
pwsh -File scripts/22-root-retry.ps1 -Rounds 5
pwsh -File scripts/30-extract-payload.ps1 -Zip D:\fw\x.zip -Partitions my_stock,system_ext
pwsh -File scripts/32-enter-fastbootd.ps1
pwsh -File scripts/31-flash-slot-a.ps1 -ImgDir D:\fw\extracted\img
pwsh -File scripts/40-restore-sdcard.ps1 -Backup D:\backup\sdcard_xxx.tar
```

```bash
adb shell "su -c 'sh /data/local/tmp/41-restore-appdata.sh com.tencent.mm'"
adb shell "su -c 'sh /data/local/tmp/50-debloat.sh'"
adb shell "sh /data/local/tmp/51-ads-off.sh"
adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh list'"
adb shell "su -c 'sh /data/local/tmp/61-install-blocked.sh'"
```

## 明确做不到的（别浪费时间）

| 需求 | 结论 |
|---|---|
| 去掉开机黄色解锁警告 | 只能回锁（有砖风险） |
| 穿戴设备刷定制版固件 | 无公开通道 |
| 状态栏/通知栏改 iOS 样式 | 要改 SystemUI，ColorOS 必失败 |
| 不 root 迁移 app 私有数据 | 只能靠 app 自带迁移 |
| 用第三方 launcher 保留原桌面布局 | 换 launcher 必然打乱布局；只想换图标请用图标包 |
