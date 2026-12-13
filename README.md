<div align="center">

# oppo-cn2global

**把 OPPO / 一加 国行机变成国际版，并把数据完整搬过去。**

一份来自真实操作现场的第一性原理手册 · 15 篇 SOP · 16 个脚本 · 可被 Agent 直接加载

[![License: MIT](https://img.shields.io/badge/License-MIT-3da639.svg?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Linux-0078d4.svg?style=flat-square)](#4-快速开始)
[![Verified](https://img.shields.io/badge/verified-real%20hardware-success.svg?style=flat-square)](#6-实机验证记录)
[![PRs](https://img.shields.io/badge/PRs-welcome-ff69b4.svg?style=flat-square)](#9-贡献)

<sub>内置 30+ 条实测报错索引 · 每条都有根因与可复制解法</sub>

</div>

---

## 目录

- [0. 这个仓库解决什么问题](#0-这个仓库解决什么问题)
- [1. 第一性原理：七个事实](#1-第一性原理七个事实)
- [2. 决策树](#2-决策树你要做哪一档)
- [3. 仓库结构](#3-仓库结构)
- [4. 快速开始](#4-快速开始)
- [5. 脚本一览](#5-脚本一览)
- [6. 实机验证记录](#6-实机验证记录)
- [7. 明确做不到的事](#7-明确做不到的事)
- [8. 安全与边界](#8-安全与边界)
- [9. 贡献](#9-贡献)
- [10. 致谢与许可](#10-致谢与许可)

---

## 0. 这个仓库解决什么问题

国行 OPPO/一加 与国际版的关系，被大量玄学说法包围：

> "国行刷不了国际版" · "刷了就没法 OTA" · "换 ROM 数据必丢" · "解锁就废了"

这些说法大多**过时或只在特定版本成立**。本仓库把它们拆成可验证的事实，然后给出：

| 你会得到 | 说明 |
|---|---|
| 🧭 **一条可执行的路线** | 15 篇按顺序编号的 SOP，每篇都有「验证点」和「回滚方式」 |
| 🛠 **一套能跑的脚本** | 备份 / root / 解包 / 刷机 / 恢复 / 去膨胀 / 装 CN 应用，占位参数化 |
| 🕳 **一张坑位地图** | `docs/14` 收录 30+ 条**逐字报错**，Ctrl+F 直接定位根因 |
| 🧠 **一份决策记录** | `docs/15` 记录"为什么不选另一条路"，防止重复踩 |

**它不是什么**：不是一键刷机工具，不是绕过验证的脚本合集，不承诺任何机型通用。

---

## 1. 第一性原理：七个事实

整个流程不是玄学，是七个可分别验证的事实叠加。**理解这七条，任何机型的同类操作都能自己推。**

<table>
<tr><th width="40">#</th><th>事实</th><th>它决定了什么</th></tr>
<tr><td>1</td><td><b>设备身份有四层</b><br><code>SoC 代号 → 市场型号 → 固件区域 → ARB 计数</code></td><td>跨区只改第 2、3 层，第 1 层永不改变、第 4 层只增不减。<br>→ <code>pre-device</code> 是唯一硬门槛，其余都是签名与容量问题。</td></tr>
<tr><td>2</td><td><b>启动链</b><br><code>XBL → ABL → (efisp GBL) → boot</code></td><td>解锁 = 让 ABL 接受非签名镜像。黄字警告来自 <code>verifiedbootstate=orange</code>，<b>没有本地开关</b>。</td></tr>
<tr><td>3</td><td><b>ARB 熔丝只增不减</b></td><td>能升不能降。跨区正确姿势是"先升到高版本，两边同档，之后随便换"。</td></tr>
<tr><td>4</td><td><b>super 容量固定</b><br>逻辑分区装在里面</td><td>双槽都刷必失败（<code>Not enough space to resize partition</code>）→ 只刷活动槽。</td></tr>
<tr><td>5</td><td><b>FBE 密钥绑用户解锁</b></td><td>锁屏时 <code>/sdcard</code> 不可用；跨版本必须<b>由 stock recovery</b> 格式化 data（fastboot <code>-w</code> 只擦不建结构 → 开机循环）。</td></tr>
<tr><td>6</td><td><b>SELinux MLS 类别 per-app</b><br><code>app_data_file:s0:c181,…</code></td><td>跨设备复制数据必须 <code>chcon</code> 到该 app 自己的标签。<br><b><code>restorecon -F</code> 会永久毁掉数据</b>（抹掉类别）。</td></tr>
<tr><td>7</td><td><b>uid 绑安装 + targetSdk 门禁</b></td><td>必须先装 App 再恢复数据；低 targetSdk 只有 <code>--bypass-low-target-sdk-block</code> 一条路。</td></tr>
</table>

<details>
<summary><b>展开：启动链与分区布局示意</b></summary>

```mermaid
graph LR
    A[XBL<br/>SoC 一级引导] --> B[ABL<br/>fastboot 协议]
    B --> C{efisp<br/>GBL payload?}
    C -- 社区 payload --> D[GBL 环境<br/>oem-unlock-toggle 可用]
    C -- 无 --> E[boot.img<br/>内核]
    D --> E
    E --> F[super 分区<br/>system / product / vendor / my_*]
    F --> G[data 分区<br/>FBE 加密]
    B -.-> H[fastboot<br/>只认物理分区]
    E -.-> I[fastbootd<br/>能刷逻辑分区]
```

</details>

---

## 2. 决策树：你要做哪一档？

```mermaid
graph TD
    S[开始] --> Q1{目标?}
    Q1 -- 只清理预装/关广告 --> A1[docs/08<br/>需要 adb；系统应用需 root]
    Q1 -- 换国际版固件 --> Q2{接受清数据+解锁?}
    Q2 -- 否 --> STOP[到此为止<br/>跨区无法保留数据]
    Q2 -- 是 --> A2[docs/03 解锁 → docs/05 刷机]
    Q1 -- 大版本升级 --> A3[docs/06<br/>OTA 或 payload 手动刷]
    Q1 -- 换机迁移数据 --> A4[docs/02 备份 → docs/07 恢复]
    Q1 -- 跨区后缺应用 --> A5[docs/09 / docs/12]
    Q1 -- 手表配不上 --> A6[docs/13]
```

---

## 3. 仓库结构

```
.
├── README.md                  ← 你在这里
├── docs/
│   ├── 01-preflight.md        设备身份 / 驱动 / ARB 记录 / 屏幕锁
│   ├── 02-backup.md           四份备份 + 三个备份坑
│   ├── 03-bootloader-unlock.md GBL payload 匹配与失败判据
│   ├── 04-root.md             preload 与 CVE+KSU 两条路线
│   ├── 05-cn-to-global.md     跨区：sideload 与 payload 手动刷
│   ├── 06-ota-upgrade.md      OTA 与 update_engine_client 的真实情况
│   ├── 07-data-restore.md     uid + SELinux MLS + 微信特例
│   ├── 08-debloat-ads.md      三类应用判定 + settings 键表
│   ├── 09-cn-only-apps.md     从固件 del-app 提取 + 破安装拦截
│   ├── 10-troubleshooting.md  症状 → 根因 → 命令（分组表）
│   ├── 11-firmware-sourcing.md 固件从哪来、怎么验、区域标记怎么读
│   ├── 12-apk-sourcing.md     APK 渠道实测表（可用/被墙）
│   ├── 13-wearables.md        手表配对与"联名版"为什么刷不了
│   ├── 14-error-catalog.md    ⭐ 30+ 条逐字报错索引
│   └── 15-adr.md              决策记录：为什么选 A 不选 B
├── scripts/
│   ├── lib/common.ps1         adb 探测 / 日志 / 重试
│   ├── 00-preflight.ps1       前置检查，产出 meta/device.json
│   ├── 10-backup-sdcard.ps1   设备端 tar → pull → sha256
│   ├── 11-backup-data.ps1     /data/data + 元数据
│   ├── 20-root-preload.sh     preload 型临时 root
│   ├── 22-root-retry.ps1      CVE+KSU 自动重试（每轮先重启）
│   ├── 30-extract-payload.ps1 解包 + pre-device 校验
│   ├── 31-flash-slot-a.ps1    只刷活动槽，失败给出腾空间命令
│   ├── 32-enter-fastbootd.ps1 稳定进入 fastbootd
│   ├── 40-restore-sdcard.ps1  恢复 /sdcard（含解锁检查）
│   ├── 41-restore-appdata.sh  单包恢复：uid + chcon 正确姿势
│   ├── 50-debloat.sh          去膨胀（可 restore）
│   ├── 51-ads-off.sh          广告/推荐开关
│   ├── 60-extract-cn-apps.sh  挂 erofs → 提取 CN 应用
│   ├── 61-install-blocked.sh  破解"已屏蔽不安全的应用"
│   └── 99-normalize-encoding.ps1 统一编码/行尾（提交前跑）
├── data/
│   ├── debloat-list.txt       去膨胀清单
│   ├── cn-apps-map.md         CN 应用目录 ↔ 包名映射
│   └── settings-keys.md       关键 settings 键速查
└── skill/SKILL.md             Agent 可加载的技能定义
```

---

## 4. 快速开始

```powershell
git clone https://github.com/<you>/oppo-cn2global.git
cd oppo-cn2global

# 0) 前置检查（会写出 meta/device.json）
powershell -File scripts/00-preflight.ps1

# 1) 备份 —— 三份，缺一不可
powershell -File scripts/10-backup-sdcard.ps1 -OutDir D:\backup
powershell -File scripts/11-backup-data.ps1   -OutDir D:\backup

# 2) 跨区刷机（先读 docs/03、docs/05！）
powershell -File scripts/30-extract-payload.ps1 -Zip D:\fw\global.zip
powershell -File scripts/32-enter-fastbootd.ps1
powershell -File scripts/31-flash-slot-a.ps1 -ImgDir D:\fw\extracted\img

# 3) 恢复
powershell -File scripts/40-restore-sdcard.ps1 -Backup D:\backup\sdcard_xxx.tar
adb push D:\backup\data_data_xxx.tar /data/local/tmp/data_data.tar
adb push scripts/41-restore-appdata.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/41-restore-appdata.sh com.tencent.mm'"
```

> PowerShell 脚本要求 **UTF-8 with BOM**（PS 5.1 读无 BOM 的中文会报语法错）。
> 提交前跑一次 `scripts/99-normalize-encoding.ps1`；`-Check` 只检查不改。

---

## 5. 脚本一览

| 脚本 | 需要 root | 作用 | 安全失败点 |
|---|:---:|---|---|
| `00-preflight.ps1` | – | 身份/驱动/磁盘/锁屏检查，落盘 meta | 只读 |
| `10-backup-sdcard.ps1` | – | 设备端 tar → pull → sha256 | 只读 |
| `11-backup-data.ps1` | ✅ | `/data/data` + 元数据 | 只读 |
| `20-root-preload.sh` | – | preload 型临时 root | 可能 panic 重启 |
| `22-root-retry.ps1` | – | 自动重试（每轮重启） | 可能 panic 重启 |
| `30-extract-payload.ps1` | – | 解包 + `pre-device` 校验 | 不匹配则中止 |
| `31-flash-slot-a.ps1` | – | 只刷活动槽 | 失败给出腾空间命令 |
| `32-enter-fastbootd.ps1` | – | 稳定进 fastbootd | 只读 |
| `40-restore-sdcard.ps1` | – | 恢复 /sdcard | 先校验解锁 |
| `41-restore-appdata.sh` | ✅ | 单包数据恢复（uid+chcon） | 先校验包已安装 |
| `50-debloat.sh` | ✅ | 去膨胀（`restore` 可逆） | 可 install-existing 恢复 |
| `51-ads-off.sh` | – | 广告开关 | 可逆 |
| `60-extract-cn-apps.sh` | ✅ | 挂 erofs 提 CN 应用 | 只读挂载 |
| `61-install-blocked.sh` | ✅ | 破低 targetSdk 拦截 | 只装不下别的 |

---

## 6. 实机验证记录

> 本仓库所有命令、报错、解法都来自下面这台设备的一次完整迁移。

| 项目 | 值 |
|---|---|
| 机型 | OPPO Find X9 Ultra（国行 `PMA110` → 国际 `CPH2841`） |
| 硬件代号 | `OP627CL1`（全程未变） |
| 固件路径 | `ColorOS 17.0.0.101 CN` → `16.0.9.403 EEA` → `17.0.1.200 EX01(IN)` |
| 内核 | `6.12.58-…-ab15213644-4k` / `6.12.69-…-ab16372235-4k` |
| 数据规模 | `/sdcard` 41.69 GB · `/data/data` 61.39 GB（110 个第三方应用） |
| 结果 | 跨区成功、系统可 OTA、照片全量恢复、微信库完整回写（156 MB）、去膨胀 19 项、CN 应用提取 7 个 |

**已验证有效的关键动作**：GBL 解锁 → `payload_dumper` 解包 → fastbootd 单槽刷写 → stock recovery 格式化 data → 逐包 uid/chcon 恢复。

---

## 7. 明确做不到的事

省得有人再花一晚上：

| 需求 | 结论 | 依据 |
|---|---|---|
| 去掉开机黄色「设备已解锁」 | **只能回锁**，且有砖风险 | `verifiedbootstate` 无本地开关 |
| 穿戴设备刷"联名/定制版"固件 | **无公开通道** | 联名差异是服务端授权资源，非独立固件 |
| 状态栏/通知栏改 iOS 风格 | **做不到** | 需改 SystemUI（签名/odex 校验） |
| 不 root 迁移 app 私有数据 | 只能靠各 App 自带迁移 | `/data/data` 权限模型 |
| 换第三方 launcher 且保留原桌面布局 | **布局必被清空** | 实测：装完桌面为空、图标全丢 |
| `update_engine_client` 在 OPPO ROM 上应用 OTA | **不可靠** | 实测 binder 名不匹配 |

---

## 8. 安全与边界

- 本仓库面向**你自己拥有的设备**。跨区会改变保修判定，解锁会清空数据。
- 所有脚本默认只做**可逆操作**；不可逆步骤（刷 bootloader、格式化 data、回锁）在文档里单独标注风险。
- 不含任何绕过付费/授权的内容；"联名版"一节只解释为什么不可行。
- **不要**在未备份的情况下执行 `05`/`06` 里的任何 `flash` 命令。

---

## 9. 贡献

最有价值的 PR 是**新坑**：

1. 在 `docs/14-error-catalog.md` 追加：**逐字报错 → 根因 → 命令 → 验证**；
2. 如果是新机型，在 `docs/11` 补充固件来源与区域标记；
3. 脚本改动请先跑 `scripts/99-normalize-encoding.ps1 -Check` 和语法自检。

详见 [CONTRIBUTING.md](CONTRIBUTING.md)。

---

## 10. 致谢与许可

- 感谢社区在 GBL payload、临时 root 方案上的长期工作；
- `payload_dumper` 及其作者；
- 所有把踩坑过程写下来的人 —— 这个仓库只是把其中一次整理成了结构。

**License: [MIT](LICENSE)** · 使用风险自负，作者不对变砖、数据丢失、保修失效负责。

<div align="center"><sub>如果这份手册帮你省下了一个晚上，欢迎点个 ⭐</sub></div>
