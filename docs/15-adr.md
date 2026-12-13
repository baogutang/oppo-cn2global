# 15 · 决策记录（ADR）

> 记录"为什么选 A 不选 B"，避免后来者重复评估，也避免有人照着错误方向再试一遍。

---

## ADR-001 跨区路线：走 payload 手动刷，而不是只依赖整合 Flasher

- **背景**：首次跨区有社区整合包（sideload 一键），但版本有限，且失败时报错信息指向性差。
- **决策**：把 payload 手动刷（`payload_dumper` + `fastboot`/`fastbootd`）作为主路径，整合包作为快速通道。
- **理由**：手动路径每一步可验证、可回滚；出问题能定位到具体分区。
- **代价**：多花 20–30 分钟解包与逐分区刷写。

---

## ADR-002 只刷「当前活动槽位」

- **背景**：A/B 设备直觉是"两个槽都刷才安全"。
- **决策**：只刷 `fastboot getvar current-slot` 报出的那一槽。
- **理由**：`super` 容量固定，双槽会让逻辑分区 resize 失败（实测 `Not enough space to resize partition`）。
- **代价**：另一槽保持旧版本，不影响启动（AVB 只看活动槽）。

---

## ADR-003 放弃 `update_engine_client` 路线

- **背景**：官方 OTA 应用器理论上最干净（自动处理槽位切换与 verity）。
- **决策**：不在 OPPO 定制 ROM 上继续尝试。
- **理由**：实测 `Failed to get IUpdateEngine binder ... NAME_NOT_FOUND`，但 `service list` 里
  确实注册了 `android.os.UpdateEngineService` —— 说明该 ROM 的 client 与服务名不匹配，
  属于 ROM 侧不兼容，不是参数问题。
- **替代**：走 ADR-001 的手动路径。

---

## ADR-004 数据恢复用 `chcon` 而不是 `restorecon`

- **背景**：SELinux 标签错会导致 app 读不到自己的数据。
- **决策**：以 `/data/data/<pkg>` 目录**自身**的标签为模板，`chcon -R` 覆盖所有子文件。
- **理由**：`restorecon`（尤其 `-F`）会按 file_contexts 重算，**抹掉 per-app 的 MLS 类别 `cXXX`**，
  导致进程（带类别）访问文件（无类别）被拒 —— 实测后果是微信启动即崩
  `Could not open the database in read/write mode`。
- **代价**：需要先拿到目录标签；对未安装的包无意义（所以必须先装 App）。

---

## ADR-005 备份用设备端 `tar`，不用 `adb pull` 整目录

- **背景**：`adb pull` 遇到中文目录名会 `Illegal byte sequence`。
- **决策**：设备端 `tar` 打包 → `adb pull` 单个文件 → 校验大小/哈希。
- **理由**：绕开 adb 的文件名编码 bug；单文件传输可断点重试、可校验。
- **代价**：需要额外一份磁盘空间。

---

## ADR-006 Root 用"临时 + 可弃"

- **背景**：数据迁移和去膨胀只需要短时间 root。
- **决策**：不追求永久 root，也不装 Magisk 体系；用完 `ksud unload` / 删除 payload。
- **理由**：减少与银行/支付类 App 的检测冲突；降低 OTA 后残留导致的异常。
- **代价**：每次需要 root 都要重跑利用（有 panic 概率）。

---

## ADR-007 去膨胀用 `pm uninstall --user 0`，不用删 APK

- **背景**：`/system` 是只读 + verity，删 APK 需 remount，风险高。
- **决策**：只做"对 user 0 卸载/禁用"，保留可逆性。
- **理由**：`cmd package install-existing` 一条命令即可恢复；不动系统分区就不破坏 OTA 与 AVB。
- **代价**：包定义仍在（会出现 `DUPLICATE_PERMISSION` 之类冲突，见 docs/14）。

---

## ADR-008 明确不做「iOS 化系统 UI」

- **背景**：用户可能希望状态栏/通知栏变 iOS 风格。
- **决策**：不提供，只在 troubleshooting 记录结论。
- **理由**：需要改 SystemUI APK（签名/odex 校验），ColorOS 上必失败；
  第三方 launcher 虽能改图标，但会**打乱原桌面布局**（实测：装完桌面变空、图标全丢）。
- **替代**：只想要图标风格 → 用主题商店的图标包，不动 launcher。
