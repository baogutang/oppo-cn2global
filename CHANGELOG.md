# Changelog

## 1.0.0 — 2026-12-13

首个版本，内容来自一次完整实机迁移（Find X9 Ultra / PMA110 国行 → CPH2841 国际版）。

### 新增
- `docs/01`–`docs/10`：preflight、备份、解锁、root、跨区刷机、OTA、数据恢复、去膨胀、CN 应用、坑位表
- `docs/11`–`docs/13`：固件来源与校验、APK 渠道实测表、穿戴设备配对与"联名版"结论
- `docs/14`：30+ 条逐字报错索引（Error Catalog）
- `docs/15`：8 条决策记录（ADR）
- `scripts/`：16 个脚本（前置检查 / 三份备份 / 两条 root 路线 / 解包 / 单槽刷写 / fastbootd / 恢复 / 去膨胀 / 广告开关 / CN 应用提取 / 破安装拦截 / 编码归一）
- `data/`：去膨胀清单、CN 应用映射、settings 键表
- `skill/SKILL.md`：可被 Agent 直接加载的技能定义

### 关键结论（写进仓库避免重复踩）
- `super` 容量固定 → 只能刷活动槽
- `restorecon -F` 会抹掉 MLS 类别 → 只能用 `chcon -R <目录标签>`
- `adb pull` 中文名报 `Illegal byte sequence` → 设备端 tar
- `update_engine_client` 在 OPPO 定制 ROM 上 binder 名不匹配 → 放弃该路线
- Android 14+ 低 targetSdk 拦截只能靠 `--bypass-low-target-sdk-block`
- 换第三方 launcher 会清空原桌面布局 → 只想换图标请用图标包
