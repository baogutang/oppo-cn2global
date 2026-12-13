# 11 · 固件从哪里来、怎么验

> 跨区刷机的第一个卡点不是技术，是**找不到包**。这篇写清楚：去哪儿找、怎么判断能不能刷、怎么验完整性。

## 1. 包名的含义（先看懂再下载）

```
CPH2841_17.0.1.200(EX01)
│      │         │
│      │         └── 区域/渠道标记
│      └──────────── 版本号（升级只能往大走）
└─────────────────── 市场型号（CPH2841=国际 / PMA110=国行）

OWW261_11_A.115           ← 手表/穿戴的编号规则（另一套）
```

区域标记常见值：

| 标记 | 含义 | 备注 |
|---|---|---|
| `EX01` | 出口/国际通用构建号 | **不等于欧洲版**；具体区域看 `product_name` |
| `CN01` | 中国国行 | 型号通常是 PMA110 |
| `EEA` | 欧洲经济区 | 包名里常见 `_EEA` |
| `IN` | 印度 | 包名里常见 `_IN` |
| `GLO` | 全球版 | |

**关键：不要只看 `EX01` 就以为拿到的是欧版。** 打开包里的 `META-INF/com/android/metadata` 看：

```
pre-device=OP627CL1                 ← 硬件代号，必须与你的一致
product_name=CPH2841IN              ← 真正的区域在这里
version_name=CPH2841_17.0.1.200(EX01)
post-security-patch-level=2026-11-01
ota-type=AB
```

## 2. 可用来源（按可靠性排序）

| 来源 | 优点 | 风险 |
|---|---|---|
| 官方 OTA（设置→系统更新） | 签名可信、增量小 | 只推当前区域、落后一两个月 |
| 官方全量包（厂商下载站/客服） | 最权威 | 不一定对外开放 |
| 国内 ROM 镜像站（如 daxiaamu 一类网盘索引） | 覆盖全、版本齐、常有 CN/EEA/IN 三个变体 | 需要自己校验 |
| 第三方固件站（广告/会员站） | 有元数据页 | 多数不给直链，文件来路不明 |
| Telegram 频道分发的整合 Flasher | 带脚本，省事 | 无法校验来源 |

**本项目实测可用的镜像站结构**（OneManager 类 PHP 索引）：

```
https://<mirror>/OPPO_Roms/<机型>/
```

这类站点有个便利：**加 `?json` 会返回目录的 JSON**，可以直接列出所有版本目录，不用点网页：

```bash
curl -s "https://<mirror>/OPPO_Roms/OPPO%20Find%20X9%20Ultra/?json" | jq '.list'
```

返回里能看到每个版本目录名（含 CN/EEA/IN 变体）与更新时间。
但**子目录里的文件名通常被隐藏**（JSON 里 `list` 为空、`childcount` 却是 1），所以下载还得用浏览器点。

## 3. 拿到包后的四步校验

```powershell
# 1) 大小
(Get-Item .\fw.zip).Length

# 2) 结构（必须是 payload.bin 的 A/B 包）
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z=[IO.Compression.ZipFile]::OpenRead((Resolve-Path .\fw.zip))
$z.Entries | Select FullName,Length

# 3) 元数据里的 pre-device / version / patch
#    见上面第 1 节的字段

# 4) payload 头部哈希（payload_properties.txt）
#    FILE_HASH / METADATA_HASH 可用于和可信来源比对
```

**判定"能不能刷"的三条硬条件**：

1. `pre-device` == 你的 `ro.boot.prjname`；
2. `version_name` 的版本号 **≥** 当前版本（ARB）；
3. `security_patch` 不低于当前（否则同样被 ARB 拦）。

## 4. 用 `?json` 找版本时的实战技巧

- 目录名里带 `降级包` 的通常是**旧版本 + 特殊刷写工具**，不要用它跨过 ARB；
- 同一版本号可能有 `_EEA` / `_IN` / 无后缀三个变体，**用 metadata 判定**，别用目录名猜；
- 目录里的 `README.md` 常含官方下载直链（带签名的 `component-ota` 链接），比网盘可靠，优先用它。

## 5. 别做的事

| 别做 | 为什么 |
|---|---|
| 用别人改过的整合包刷 bootloader 分区 | 引导链无法校验，砖了没救 |
| 跨 ARB 降级 | bootloader 直接拒绝启动，无软件手段可解 |
| 只信文件名不看 metadata | `EX01` ≠ 欧版，很多人栽在这里 |
| 用「救砖包」当升级包 | 救砖包往往带完整擦除脚本 |
