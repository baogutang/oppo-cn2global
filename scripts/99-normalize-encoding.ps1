# 99-normalize-encoding.ps1 —— 统一仓库文件编码与行尾（提交前跑一次）
#
# 为什么需要:
#   Windows PowerShell 5.1 默认按 ANSI 读取无 BOM 的 .ps1；
#   带中文的脚本会被解析成乱码并报 "意外的标记" 之类的语法错误。
#   → 所有 .ps1 必须是 UTF-8 **with BOM**
#   shell 脚本反过来：**不能有 BOM**，且必须是 LF，否则手机上 sh 会报
#   "not found" 或直接把 BOM 当成命令名的一部分。
#
# 用法: pwsh -File scripts/99-normalize-encoding.ps1 [-Check]

param([switch]$Check)

$root = Split-Path -Parent $PSScriptRoot
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$bad = 0

# --- .ps1: UTF-8 with BOM, LF ---
Get-ChildItem $root -Recurse -Filter *.ps1 | ForEach-Object {
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [IO.File]::ReadAllText($_.FullName, $utf8NoBom)
    $hasCrlf = $text.Contains("`r`n")
    $norm = $text.Replace("`r`n", "`n")

    if ($Check) {
        if (-not $hasBom -or $hasCrlf) { Write-Host ("  BAD  {0}  (BOM={1} CRLF={2})" -f $_.Name, $hasBom, $hasCrlf); $script:bad++ }
        else { Write-Host ("  ok   {0}" -f $_.Name) }
    } else {
        [IO.File]::WriteAllText($_.FullName, $norm, $utf8Bom)
        Write-Host ("  fixed .ps1  {0}" -f $_.Name)
    }
}

# --- .sh: no BOM, LF ---
Get-ChildItem $root -Recurse -Filter *.sh | ForEach-Object {
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [IO.File]::ReadAllText($_.FullName, $utf8NoBom)
    $hasCrlf = $text.Contains("`r`n")
    $norm = $text.Replace("`r`n", "`n")
    if ($hasBom) { $norm = $norm.TrimStart([char]0xFEFF) }

    if ($Check) {
        if ($hasBom -or $hasCrlf) { Write-Host ("  BAD  {0}  (BOM={1} CRLF={2})" -f $_.Name, $hasBom, $hasCrlf); $script:bad++ }
        else { Write-Host ("  ok   {0}" -f $_.Name) }
    } else {
        [IO.File]::WriteAllText($_.FullName, $norm, $utf8NoBom)
        Write-Host ("  fixed .sh   {0}" -f $_.Name)
    }
}

if ($Check) {
    if ($bad -gt 0) { Write-Host "`n$bad 个文件编码/行尾不合规" -ForegroundColor Red; exit 1 }
    Write-Host "`n全部合规" -ForegroundColor Green
}
