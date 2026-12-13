# 贡献指南

## 最有价值的贡献：一个新坑

这个仓库的价值几乎全部来自**真实报错**。所以最受欢迎的 PR 是：

在 `docs/14-error-catalog.md` 里追加一条，格式固定：

```markdown
### `<报错原文，尽量逐字>`
```
<把原始输出粘进来，包含前后各 2–3 行上下文>
```
**根因**：一句话说清机制，不要写"可能是"。
**解法**：
```bash
<可直接复制的命令>
```
**验证**：怎么确认真的解决了。
**出处**：机型 / 固件版本 / 内核版本。
```

## 提交前自检

```powershell
# 1) 编码与行尾（.ps1 必须 UTF-8 BOM，.sh 必须 LF 且无 BOM）
powershell -File scripts/99-normalize-encoding.ps1 -Check

# 2) PowerShell 语法
Get-ChildItem scripts -Recurse -Filter *.ps1 | ForEach-Object {
    $e=$null;$t=$null
    [void][System.Management.Automation.Language.Parser]::ParseFile($_.FullName,[ref]$t,[ref]$e)
    if ($e.Count) { "$($_.Name): L$($e[0].Extent.StartLineNumber) $($e[0].Message)" }
}

# 3) shell 语法（Git for Windows 自带 bash）
& "C:\Program Files\Git\bin\bash.exe" -n scripts/41-restore-appdata.sh
```

**为什么编码这么严格**：Windows PowerShell 5.1 会按 ANSI 读取无 BOM 的 `.ps1`，
中文注释/字符串会让解析器报 `意外的标记` 之类假错误（本仓库作者踩过）。
反过来 `.sh` 一旦有 BOM，手机上 `sh` 会把 BOM 当成命令名的一部分。

## 文档风格

- 每篇 SOP 必须有：**前提 → 步骤 → 验证点 → 回滚方式**；
- 命令必须可直接复制，占位符用 `<尖括号>` 或 `$变量`；
- 不写"应该可以"、"可能"；不确定就写成待验证项；
- 涉及不可逆操作（刷 bootloader、格式化 data、回锁）必须在该行上方加粗警告。

## 脚本风格

- PowerShell 5.1 兼容（不用 `&&`、`||`、三元运算符、`??`）；
- 不用 PowerShell 自动变量（`$args`、`$input`、`$matches`）作普通变量名；
- 每个脚本支持静默失败并写出日志到 `logs/`；
- 破坏性操作前必须有一次显式校验（如包是否已安装、设备是否已解锁）。

## PR 流程

1. fork → 新建分支 `docs/<主题>` 或 `fix/<问题>`；
2. 只改必要文件，不要重排无关段落（diff 越干净越好）；
3. PR 描述里贴：**机型 / 固件版本 / 复现步骤 / 前后对比**；
4. 如果改动脚本，附上自检 3 条的输出。

## 不接受的 PR

- 一键傻瓜脚本（把判断逻辑藏起来的东西，出问题没法定位）；
- 来源不明的固件/工具链接（尤其是整合包、改过的 bootloader 镜像）；
- 任何绕过付费/授权的内容；
- 纯格式化/重排 diff。
