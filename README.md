# Find X9 Ultra 国行 → 国际版：可复用工具箱

> 把一个真实过程（OPPO Find X9 Ultra / PMA110 国行 ColorOS 17 → CPH2841 国际版 ColorOS 16 → OTA 到国际版 17）里
> 所有踩过的坑、验证过的命令、可复用的脚本，沉淀成一套可复制到其他机器上的方法论。
>
> **这不是"一键刷机工具"。** 这是一份带第一性原理分析的工程手册 + 一组按需调用的脚本。

---

## 0. 先读这一段（重要）

| 你能得到什么 | 你需要付出什么 |
|---|---|
| 国行机器跑国际版固件、去掉国内系统预装 | **解锁 bootloader**（会清空数据，且不可逆地降低某些保修判定） |
| 跨区刷机后仍能 OTA 升级 | 一次完整的 `/data` 备份（几十 GB） |
| 临时 root（用于数据迁移、去膨胀） | 接受**小概率内核 panic 重启** |
| 应用数据（微信等）跨 ROM 迁移 | 逐个 app 处理 uid + SELinux 标签的耐心 |

**不适合做的场景**：机器还在保修期且你在意保修、没有第二台设备做备份中转、不能接受数据丢失风险。

---

## 1. 第一性原理：这件事为什么能做、边界在哪

整个操作不是"刷机玄学"，是七个可以分别验证的事实叠加。

### 1.1 设备身份有四层，跨区只改第四层

```
① SoC/项目代号   OP627CL1        ← 不变，写死在硬件
② 市场型号       CPH2841 (国际) / PMA110 (国行)   ← 由固件决定
③ 固件区域       EEA / IN / CN / GLO             ← 由固件决定
④ ARB 回滚计数   rollback index                   ← 熔丝，只能升
```

**结论**：所谓"国行刷国际版"，本质是把 ②③ 换掉，① 永远不变、④ 只增不减。
所以 `pre-device=OP627CL1` 的固件才能刷进来 —— 这是所有校验里最硬的一道门，其余都是签名与容量问题。

### 1.2 启动链与解锁的边界

```
XBL (SoC 一级引导)
  └─ ABL (二级引导，fastboot 协议实现在这里)
       └─ 可选 GBL (efisp 分区里的 EFI 应用，社区用来绕过官方解锁限制)
            └─ boot.img (内核)
```

- **解锁 bootloader = 让 ABL 接受非官方签名的 boot 等分区**。解锁后 `ro.boot.verifiedbootstate=orange`，开机必然出现黄色警告，这行字**没有本地开关可以关**，只能通过回锁（要求所有分区都是官方签名）消除。
- OPPO 官方 `fastboot flashing unlock` 在国行被禁用；社区做法是**用与固件版本匹配的 GBL payload 覆盖 `efisp`**，拿到 `OEM UNLOCK ALLOWED` 后再执行标准解锁流程。**payload 与固件版本必须严格匹配**，不匹配的表现是 `fastboot flashing unlock` 返回 `Unrecognized command`。
- **解锁后永远不要回锁**，除非你确认所有分区（含 recovery、vbmeta、efisp）都已还原为官方镜像。回锁时校验失败 → 无法开机，只能重新解锁（再清一次数据）。

### 1.3 ARB：为什么"能升不能降"

熔丝里记录 rollback index。固件声明的 index 低于熔丝值 → bootloader 直接拒绝启动，**没有任何软件手段可解**。
所以：
- CN 16 → EU 17：✅（升）
- EU 16 → CN 17：✅（升）
- EU 17 → CN 16：❌ 变砖

**跨区前第一件事：记录当前 `ro.build.version.oplusrom` 与 ARB 计数**（`fastboot getvar` 或系统属性），并想清楚后续要不要降级。

### 1.4 A/B 槽位 + super 动态分区：为什么"两个槽都刷"会失败

`super` 是一个固定容量的物理分区，里面装着 `system / product / vendor / my_stock …` 等逻辑分区，每个槽位一套。
同时刷 `_a` 和 `_b` 会让 super 容量翻倍 → `Not enough space to resize partition`。

**正确做法：只刷当前活动槽位（`fastboot getvar current-slot`），必要时先 `fastboot delete-logical-partition <name>_b` 腾空间。**

### 1.5 FBE：为什么 `/sdcard` 有时候是空的、目录名是乱码

文件级加密（FBE）的密钥在**用户解锁（输入 PIN/图案）之后**才可用。锁屏状态下：
- `/sdcard` 挂载点存在但内容为空；
- `/data/media/0` 下出现 `-UR7cAAAAAB_...` 这类乱码目录名。

**结论**：任何 `/sdcard` 备份/恢复，必须先解锁屏幕并保持亮屏（`settings put global stay_on_while_plugged_in 7`）。
跨大版本刷机必须格式化 `/data`，且**必须让新固件的 stock recovery 去格式化**（在 fastboot 里 `-w` 只擦不建文件系统，OPPO 的 FBE 需要 recovery 建目录结构，否则开机循环）。

### 1.6 SELinux MLS 类别：为什么数据复制过去后 app 闪退

每个 app 的数据目录标签形如：

```
u:object_r:app_data_file:s0:c181,c257,c512,c768     ← 注意 c181 这个类别
```

类别（category）是**每台设备安装时分配**的，进程带着自己的类别去访问文件，标签不匹配就是 `EACCES`。
典型症状：微信启动即崩，日志

```
SQLiteException: Could not open the database in read/write mode
```

**结论**：跨设备复制 app 数据，必须
1. 用 `chown -R <新uid>:<新uid>`；
2. 用 **`chcon -R u:object_r:app_data_file:s0:<该app的类别>`** 显式指定类别。
   **不要用 `restorecon -F`** —— 它会把 MLS 类别抹成 `s0`，抹掉之后文件就再也读不出来了（本项目的坑之一）。

### 1.7 应用数据的其它两道门

- **uid 绑定**：tar 里记的是旧系统 uid（如 10086），新系统会分配不同 uid（如 10437）。必须按包名查新 uid 再 chown。
- **低 targetSdk 安装限制**：Android 14+ 默认拒绝安装 `targetSdk` 过旧的应用，报「已屏蔽不安全的应用（针对旧版 Android 开发）」。解法只有一个：`adb install --bypass-low-target-sdk-block`。

---

## 2. 决策树：你要做哪一档？

```
只想清理预装/关广告？
  └─ 跳到 docs/08-debloat-ads.md（不需要解锁，需要 adb；系统级应用需要 root）

想要国际版固件（跨区）？
  ├─ 能接受清数据 + 解锁？ → docs/03 → docs/05
  └─ 不能 → 停在这里，跨区无法在不清理数据的前提下完成

已经有国际版，想升到更高版本？
  └─ docs/06-ota-upgrade.md（两条路：OTA 全量包 sideload / payload 手动刷 slot）

换机要把旧机数据搬过来？
  └─ docs/02（备份） + docs/07（恢复）
```

---

## 3. 仓库结构

```
docs/     10 篇 SOP，按执行顺序编号，每篇都有"验证点"和"回滚方式"
scripts/  按编号的可执行脚本（PowerShell + POSIX sh），全部支持 --help 风格的占位参数
data/     去膨胀清单、CN/国际版应用差异表、settings 键表
skill/    DSH/Claude 类 agent 可直接加载的 SKILL.md
```

## 4. 使用方式

```powershell
git clone <this repo>
cd oppo-x9u-toolkit
# 0) 前置检查（设备识别、工具链、驱动）
pwsh -File scripts/00-preflight.ps1
# 1) 备份（三份：sdcard / data/data / 分区镜像）
pwsh -File scripts/10-backup-sdcard.ps1
pwsh -File scripts/11-backup-data.ps1
pwsh -File scripts/12-backup-partitions.ps1
# 2) 解锁（读 docs/03 再执行！）
pwsh -File scripts/22-root-retry.ps1   # 仅当需要 root 时才用
# 3) 刷跨区固件
pwsh -File scripts/30-extract-payload.ps1 -Zip <固件.zip>
pwsh -File scripts/32-enter-fastbootd.ps1
pwsh -File scripts/31-flash-slot-a.ps1
# 4) 恢复
pwsh -File scripts/40-restore-sdcard.ps1
sudo sh scripts/41-restore-appdata.sh --package com.tencent.mm
```

## 5. 已知边界（写在这里防止别人白折腾）

| 想要 | 结论 |
|---|---|
| 去掉开机黄色「设备已解锁」警告 | 只能回锁；回锁有砖风险 |
| 手表/耳机等穿戴设备跨区刷定制版固件 | 无公开通道，不要尝试 |
| 把状态栏/通知栏改成 iOS 样式 | 需要改 SystemUI，ColorOS 上必然失败 |
| 不 root 就迁移 app 私有数据 | 只能靠 app 自带的迁移功能（微信/支付宝等有，但不是全部） |
| 跨区后保留原区域的云服务 | 部分云服务绑定区域，跨区后不可用 |

## 6. 贡献

踩到新坑请提 PR：在 `docs/10-troubleshooting.md` 追加一条 **症状 → 根因 → 命令 → 验证**，并在 `data/` 补上对应数据表。格式见该文件头部。

## License

MIT
