<div align="center">

<img src="assets/banner.svg" alt="oppo-cn2global" width="100%" />

<br/>

**把 OPPO / 一加 国行机变成国际版，并把数据完整搬过去。**

一份来自真实操作现场的第一性原理手册 —— 不是玄学，是可复现的工程记录。

<br/>

[![License](https://img.shields.io/badge/LICENSE-MIT-3DDC84?style=for-the-badge&labelColor=0D1526)](LICENSE)
[![Docs](https://img.shields.io/badge/DOCS-15%20SOP-4CC2FF?style=for-the-badge&labelColor=0D1526)](#-仓库地图)
[![Scripts](https://img.shields.io/badge/SCRIPTS-16-A78BFA?style=for-the-badge&labelColor=0D1526)](#-脚本一览)
[![Verified](https://img.shields.io/badge/VERIFIED-REAL%20DEVICE-F59E0B?style=for-the-badge&labelColor=0D1526)](#-实机验证记录)
[![PRs](https://img.shields.io/badge/PRs-WELCOME-EC4899?style=for-the-badge&labelColor=0D1526)](CONTRIBUTING.md)

<sub>

[快速开始](#-快速开始) · [七个事实](#-第一性原理七个事实) · [决策树](#-决策路径) · [报错索引](docs/14-error-catalog.md) · [做不到的事](#-明确做不到的六件事) · [决策记录](docs/15-adr.md)

</sub>

</div>

> [!WARNING]
> **不可逆操作预警**：本文档包含解锁 bootloader、跨区刷机、格式化 data、回锁等步骤。
> 每一条都会**清空数据**，部分会**改变保修判定**。执行前请完整读完对应 SOP 并做好三份备份。
> 作者不对变砖、数据丢失、保修失效负责。

---

## ⚡ 30 秒看懂

<table>
<tr>
<td width="25%" align="center"><h3>🧭</h3><b>一条可执行的路线</b><br/><sub>15 篇按顺序编号的 SOP<br/>每篇都有「验证点」与「回滚方式」</sub></td>
<td width="25%" align="center"><h3>🛠</h3><b>一套能跑的脚本</b><br/><sub>备份 / root / 解包 / 刷机 / 恢复<br/>参数化，破坏性操作前有校验</sub></td>
<td width="25%" align="center"><h3>🕳</h3><b>一张坑位地图</b><br/><sub>30+ 条<b>逐字报错</b><br/>Ctrl+F 直接定位根因</sub></td>
<td width="25%" align="center"><h3>🧠</h3><b>一份决策记录</b><br/><sub>8 条 ADR：<br/>为什么不选另一条路</sub></td>
</tr>
</table>

<br/>

<table>
<tr><th align="left">✅ 它是什么</th><th align="left">❌ 它不是什么</th></tr>
<tr>
<td valign="top">
<ul>
<li>可复现的工程记录（含失败与代价）</li>
<li>可被 Agent 直接加载的技能定义</li>
<li>面向<b>你自己拥有的设备</b></li>
<li>每个结论都附依据</li>
</ul>
</td>
<td valign="top">
<ul>
<li>一键刷机工具（判断逻辑全部显式）</li>
<li>通用于所有机型的银弹</li>
<li>绕过验证 / 授权的合集</li>
<li>承诺「绝不丢数据」</li>
</ul>
</td>
</tr>
</table>

---

## 🧠 第一性原理：七个事实

> 整个流程不是玄学，是七个可分别验证的事实叠加。
> **理解这七条，任何机型的同类操作都能自己推。**

<table>
<tr>
  <th width="44" align="center">#</th>
  <th width="34%">事实</th>
  <th>它决定了什么</th>
</tr>

<tr>
  <td align="center"><b>1</b></td>
  <td><b>设备身份有四层</b><br/>
      <code>SoC 代号 → 市场型号 → 固件区域 → ARB 计数</code></td>
  <td>跨区只改第 2、3 层。第 1 层永不改变，第 4 层只增不减。<br/>
      → <code>pre-device</code> 是唯一硬门槛，其余都是签名与容量问题。</td>
</tr>

<tr>
  <td align="center"><b>2</b></td>
  <td><b>启动链</b><br/>
      <code>XBL → ABL → (efisp GBL) → boot</code></td>
  <td>解锁 = 让 ABL 接受非签名镜像。<br/>
      黄色警告来自 <code>verifiedbootstate=orange</code>，<b>没有本地开关</b>。</td>
</tr>

<tr>
  <td align="center"><b>3</b></td>
  <td><b>ARB 熔丝只增不减</b></td>
  <td>能升不能降。跨区的正确姿势是「先升到高版本，两边同档，之后随便换」。</td>
</tr>

<tr>
  <td align="center"><b>4</b></td>
  <td><b>super 容量固定</b><br/>
      <sub>逻辑分区装在里面</sub></td>
  <td>双槽都刷必失败（<code>Not enough space to resize partition</code>）→ 只刷活动槽。</td>
</tr>

<tr>
  <td align="center"><b>5</b></td>
  <td><b>FBE 密钥绑用户解锁</b></td>
  <td>锁屏时 <code>/sdcard</code> 不可用；跨版本必须<b>由 stock recovery</b> 格式化 data<br/>
      （fastboot <code>-w</code> 只擦不建结构 → 开机循环）。</td>
</tr>

<tr>
  <td align="center"><b>6</b></td>
  <td><b>SELinux MLS 类别 per-app</b><br/>
      <code>app_data_file:s0:c181,…</code></td>
  <td>跨设备复制数据必须 <code>chcon</code> 到该 app 自己的标签。<br/>
      <b><code>restorecon -F</code> 会永久毁掉数据</b>——它抹掉类别。</td>
</tr>

<tr>
  <td align="center"><b>7</b></td>
  <td><b>uid 绑安装 + targetSdk 门禁</b></td>
  <td>必须先装 App 再恢复数据；低 targetSdk 只有<br/>
      <code>--bypass-low-target-sdk-block</code> 一条路。</td>
</tr>
</table>

<details>
<summary><b>🔍 展开：启动链与分区布局</b></summary>

<br/>

```mermaid
flowchart LR
    A["XBL<br/>SoC 一级引导"] --> B["ABL<br/>fastboot 协议"]
    B --> C{"efisp<br/>GBL payload?"}
    C -- 社区 payload --> D["GBL 环境<br/>oem-unlock-toggle 可用"]
    C -- 无 --> E["boot.img<br/>内核"]
    D --> E
    E --> F["super 分区<br/>system / product / vendor / my_*"]
    F --> G["data 分区<br/>FBE 加密"]

    B -.-> N1["fastboot<br/>只认物理分区"]
    E -.-> N2["fastbootd<br/>能刷逻辑分区"]

    classDef hw fill:#0D1526,stroke:#3DDC84,color:#E2E8F0
    classDef sw fill:#0D1526,stroke:#4CC2FF,color:#E2E8F0
    classDef st fill:#0D1526,stroke:#A78BFA,color:#E2E8F0
    classDef nt fill:#0B1220,stroke:#64748B,color:#94A3B8,stroke-dasharray: 4 3
    class A,B hw
    class C,D,E,F st
    class G sw
    class N1,N2 nt
```

</details>

---

## 🗺 决策路径

```mermaid
flowchart TD
    S(["开始"]) --> Q1{"你的目标？"}

    Q1 -- 只清理预装 / 关广告 --> A1["docs/08 · 去膨胀<br/><sub>需要 adb；系统应用需 root</sub>"]
    Q1 -- 换国际版固件 --> Q2{"接受清数据 + 解锁？"}
    Q1 -- 大版本升级 --> A3["docs/06 · OTA / 全量包"]
    Q1 -- 换机迁移数据 --> A4["docs/02 备份 → docs/07 恢复"]
    Q1 -- 跨区后缺应用 --> A5["docs/09 · 10 / docs/12 · 渠道表"]
    Q1 -- 手表配不上 --> A6["docs/13 · 穿戴设备"]

    Q2 -- 否 --> STOP["⛔ 到此为止<br/><sub>跨区无法保留数据</sub>"]
    Q2 -- 是 --> A2["docs/03 解锁 → docs/05 刷机"]

    classDef start fill:#3DDC84,stroke:#3DDC84,color:#062A17,stroke-width:2px
    classDef q fill:#0D1526,stroke:#4CC2FF,color:#E2E8F0
    classDef ok fill:#0D1526,stroke:#3DDC84,color:#CBD5E1
    classDef no fill:#2A0F14,stroke:#F87171,color:#FCA5A5

    class S start
    class Q1,Q2 q
    class A1,A2,A3,A4,A5,A6 ok
    class STOP no
```

---

## 📦 仓库地图

```
.
├── 📄 README.md                     你在这里
├── 🎨 assets/banner.svg             仓库横幅
│
├── 📚 docs/
│   ├── 01-preflight.md              设备身份 / 驱动 / ARB 记录 / 屏幕锁
│   ├── 02-backup.md                 四份备份 + 三个备份坑
│   ├── 03-bootloader-unlock.md      GBL payload 匹配与失败判据
│   ├── 04-root.md                   preload 与 CVE+KSU 两条路线
│   ├── 05-cn-to-global.md           跨区：sideload 与 payload 手动刷
│   ├── 06-ota-upgrade.md            OTA 与 update_engine_client 的真实情况
│   ├── 07-data-restore.md           uid + SELinux MLS + 微信特例
│   ├── 08-debloat-ads.md            三类应用判定 + settings 键表
│   ├── 09-cn-only-apps.md           从固件 del-app 提取 + 破安装拦截
│   ├── 10-troubleshooting.md        症状 → 根因 → 命令（分组表）
│   ├── 11-firmware-sourcing.md      固件来源 / 区域标记 / 四步校验
│   ├── 12-apk-sourcing.md           APK 渠道实测表（可用 / 被墙）
│   ├── 13-wearables.md              手表配对与「联名版」不可行论证
│   ├── 14-error-catalog.md          ⭐ 30+ 条逐字报错索引
│   └── 15-adr.md                    决策记录：为什么选 A 不选 B
│
├── ⚙️ scripts/
│   ├── lib/common.ps1               adb 探测 / 日志 / 重试
│   ├── 00-preflight.ps1             …
│   └── 99-normalize-encoding.ps1    统一编码与行尾（提交前跑）
│
├── 🗃 data/                         去膨胀清单 / CN 应用映射 / settings 键表
└── 🤖 skill/SKILL.md                可被 Agent 加载的技能定义
```

<details>
<summary><b>📋 展开完整脚本清单</b></summary>

<br/>

| 脚本 | root | 作用 | 失败时的安全性 |
|---|:--:|---|---|
| `00-preflight.ps1` | – | 身份/驱动/磁盘/锁屏检查 → `meta/device.json` | 只读 |
| `10-backup-sdcard.ps1` | – | 设备端 tar → pull → sha256 | 只读 |
| `11-backup-data.ps1` | ✅ | `/data/data` + 五份元数据 | 只读 |
| `20-root-preload.sh` | – | preload 型临时 root | 可能 panic 重启 |
| `22-root-retry.ps1` | – | CVE+KSU 自动重试（每轮先重启） | 可能 panic 重启 |
| `30-extract-payload.ps1` | – | 解包 + `pre-device` 校验 | 不匹配则中止 |
| `31-flash-slot-a.ps1` | – | 只刷活动槽 | 失败时打印腾空间命令 |
| `32-enter-fastbootd.ps1` | – | 稳定进入 fastbootd | 只读 |
| `40-restore-sdcard.ps1` | – | 恢复 `/sdcard` | 先校验是否已解锁 |
| `41-restore-appdata.sh` | ✅ | 单包恢复（uid + chcon） | 先校验包已安装 |
| `50-debloat.sh` | ✅ | 去膨胀（`restore` 可逆） | `install-existing` 可恢复 |
| `51-ads-off.sh` | – | 广告 / 推荐开关 | 可逆 |
| `60-extract-cn-apps.sh` | ✅ | 挂 erofs 提取 CN 应用 | 只读挂载 |
| `61-install-blocked.sh` | ✅ | 破低 targetSdk 拦截 | 只装不改系统 |
| `99-normalize-encoding.ps1` | – | 统一 `.ps1`（UTF-8 BOM）与 `.sh`（LF） | `-Check` 只检查 |

</details>

---

## 🚀 快速开始

```powershell
git clone https://github.com/baogutang/oppo-cn2global.git
cd oppo-cn2global

# ⓪ 前置检查（产出 meta/device.json）
powershell -File scripts/00-preflight.ps1

# ① 备份 —— 三份，缺一不可
powershell -File scripts/10-backup-sdcard.ps1 -OutDir D:\backup
powershell -File scripts/11-backup-data.ps1   -OutDir D:\backup

# ② 跨区刷机（先读 docs/03、docs/05！）
powershell -File scripts/30-extract-payload.ps1 -Zip D:\fw\global.zip
powershell -File scripts/32-enter-fastbootd.ps1
powershell -File scripts/31-flash-slot-a.ps1 -ImgDir D:\fw\extracted\img

# ③ 恢复
powershell -File scripts/40-restore-sdcard.ps1 -Backup D:\backup\sdcard_xxx.tar
adb push D:\backup\data_data_xxx.tar /data/local/tmp/data_data.tar
adb push scripts/41-restore-appdata.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/41-restore-appdata.sh com.tencent.mm'"
```

> [!TIP]
> **PowerShell 编码规则**：`.ps1` 必须是 **UTF-8 with BOM**（PS 5.1 读无 BOM 的中文会报"意外的标记"）；
> `.sh` 必须 **LF 且无 BOM**（否则手机上 `sh` 会把 BOM 当命令名）。
> 提交前跑一次 `scripts/99-normalize-encoding.ps1 -Check`。

> [!NOTE]
> **Agent 用法**：`skill/SKILL.md` 是一份可直接加载的技能定义，
> 说一句「OPPO 刷机」就能让 Agent 进入这套 SOP，并按 `docs/14` 定位报错。

---

## 🛠 脚本一览

| | 阶段 | 脚本 | 一句话 |
|:--:|---|---|---|
| 🔍 | 检查 | `00-preflight.ps1` | 一次把身份/驱动/磁盘/锁屏全查完 |
| 💾 | 备份 | `10` `11` | `/sdcard` 与 `/data/data` 各自成 tar + 哈希 |
| 🔓 | 解锁 | `docs/03` | GBL payload → toggle → `flashing unlock`（toggle 是一次性的） |
| 🧪 | root | `20` `22` | 两条路线按内核版本二选一，失败会 panic 重启 |
| 📦 | 解包 | `30` | `payload.bin` → 镜像，并校验 `pre-device` |
| ⚡ | 刷机 | `32` → `31` | 先进 fastbootd，再只刷活动槽 |
| ♻️ | 恢复 | `40` `41` | `/sdcard` + 单包数据（uid/chcon 正确姿势） |
| 🧹 | 精简 | `50` `51` | 去膨胀 + 关广告（全部可逆） |
| 🧩 | 补应用 | `60` `61` | 从固件提取 CN 应用 / 破低 targetSdk 拦截 |

---

## ✅ 实机验证记录

> 本仓库所有命令、报错、解法都来自下面这**一台设备的一次完整迁移**。

<table>
<tr><th align="left" width="26%">项目</th><th align="left">值</th></tr>
<tr><td>机型</td><td>OPPO Find X9 Ultra（国行 <code>PMA110</code> → 国际 <code>CPH2841</code>）</td></tr>
<tr><td>硬件代号</td><td><code>OP627CL1</code>（全程未变 —— 这是能刷的物理前提）</td></tr>
<tr><td>固件路径</td><td><code>ColorOS 17.0.0.101 CN</code> → <code>16.0.9.403 EEA</code> → <code>17.0.1.200 EX01(IN)</code></td></tr>
<tr><td>内核</td><td><code>6.12.58-…-ab15213644-4k</code> / <code>6.12.69-…-ab16372235-4k</code></td></tr>
<tr><td>数据规模</td><td><code>/sdcard</code> 41.69 GB · <code>/data/data</code> 61.39 GB · 110 个第三方应用</td></tr>
<tr><td>结果</td><td>跨区成功 · 系统可继续 OTA · 照片全量恢复 · 微信库（156 MB）完整回写 · 去膨胀 19 项 · 从固件提取并安装 7 个 CN 应用</td></tr>
</table>

**已验证有效的关键动作链**：

```
GBL 解锁 → payload_dumper 解包 → fastbootd 单槽刷写 → stock recovery 格式化 data
        → 逐包 uid/chcon 恢复 → 系统正常启动并可升级
```

---

## ⛔ 明确做不到的六件事

> 省得有人再花一晚上。每一条都附带依据。

| 需求 | 结论 | 依据 |
|---|:--:|---|
| 去掉开机黄色「设备已解锁」 | ❌ 只能回锁 | `verifiedbootstate` 无本地开关；回锁有砖风险 |
| 穿戴设备刷「联名 / 定制版」固件 | ❌ 无公开通道 | 联名差异是服务端授权资源，不是独立固件 |
| 状态栏 / 通知栏改 iOS 风格 | ❌ 做不到 | 需改 SystemUI APK（签名 / odex 校验） |
| 不 root 迁移 app 私有数据 | ⚠️ 只能靠 App 自带迁移 | `/data/data` 权限模型 |
| 换第三方 launcher 且保留原桌面布局 | ❌ 布局必被清空 | 实测：装完桌面为空、图标全丢 |
| `update_engine_client` 在 OPPO ROM 上应用 OTA | ❌ 不可靠 | 实测 binder 名与服务注册名不匹配 |

---

## 🗓 Roadmap

- [x] 15 篇 SOP（preflight → ADR）
- [x] 16 个脚本 + 编码归一工具
- [x] 30+ 条逐字报错索引
- [x] Agent 技能定义
- [ ] 第二台机型复现（换硬件代号验证通用性）
- [ ] 恢复流程的自动化编排（当前按包名逐个跑）
- [ ] 微信离线解密导出脚本（DB key 已能推导，缺导出器）
- [ ] 英文版 README / docs

---

## 🤝 贡献

> 最有价值的 PR 是**一个新坑**。

1. 在 [`docs/14-error-catalog.md`](docs/14-error-catalog.md) 追加：**逐字报错 → 根因 → 命令 → 验证**；
2. 新机型 → 在 [`docs/11`](docs/11-firmware-sourcing.md) 补固件来源与区域标记；
3. 脚本改动 → 先跑 `scripts/99-normalize-encoding.ps1 -Check` 与语法自检。

详见 [CONTRIBUTING.md](CONTRIBUTING.md) · 变更记录见 [CHANGELOG.md](CHANGELOG.md)

---

<div align="center">

### ⭐ 如果这份手册帮你省下了一个晚上

<a href="https://github.com/baogutang/oppo-cn2global/stargazers">
  <img src="https://img.shields.io/github/stars/baogutang/oppo-cn2global?style=for-the-badge&color=3DDC84&labelColor=0D1526" alt="stars"/>
</a>
<a href="https://github.com/baogutang/oppo-cn2global/network/members">
  <img src="https://img.shields.io/github/forks/baogutang/oppo-cn2global?style=for-the-badge&color=4CC2FF&labelColor=0D1526" alt="forks"/>
</a>
<a href="https://github.com/baogutang/oppo-cn2global/issues">
  <img src="https://img.shields.io/github/issues/baogutang/oppo-cn2global?style=for-the-badge&color=A78BFA&labelColor=0D1526" alt="issues"/>
</a>

<br/><br/>

<sub><b>MIT License</b> · 使用风险自负 · 作者不对变砖、数据丢失、保修失效负责</sub>

<br/>

<sub>Built from a real migration, not from a blog post.</sub>

</div>
