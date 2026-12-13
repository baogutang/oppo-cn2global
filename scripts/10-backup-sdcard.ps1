# 10-backup-sdcard.ps1 —— 备份 /sdcard（设备端打包，避免中文名编码问题）
# 用法: pwsh -File scripts/10-backup-sdcard.ps1 [-OutDir D:\backup\sdcard] [-PullDir]
param(
    [string]$OutDir = (Join-Path $env:USERPROFILE 'oppo-backup'),
    [switch]$PullDir   # 逐目录 pull 的兜底模式
)
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== backup /sdcard ===="
$serial = Get-DeviceSerial
if (-not (Assert-UnlockedScreen)) { Write-Log "请先解锁屏幕" 'ERROR'; exit 1 }

New-Item -ItemType Directory -Force $OutDir | Out-Null
$tag = Get-Date -Format 'yyyyMMdd_HHmm'

if ($PullDir) {
    Write-Log "模式: 逐目录 pull（慢，但避开 tar 内存问题）"
    $top = (& $script:Adb shell 'ls /sdcard' 2>&1) | Where-Object { $_ -and $_ -notmatch '^/sdcard$' }
    foreach ($d in $top) {
        $d = $d.Trim()
        if (-not $d) { continue }
        Write-Log "pull $d"
        & $script:Adb pull "/sdcard/$d" (Join-Path $OutDir $d) 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Log "  $_" }
    }
    exit 0
}

$tar = "/data/local/tmp/sdcard_$tag.tar"
Write-Log "设备端打包: $tar"
$r = (& $script:Adb shell "cd /sdcard && tar -cf $tar ." 2>&1) -join "`n"
Write-Log ($r -replace '\s+', ' ')

$size = ((& $script:Adb shell "stat -c %s $tar" 2>&1) -join '').Trim()
Write-Log "tar 大小: $size 字节"
if ($size -match '^\d+$' -and [int64]$size -lt 1024) { Write-Log "tar 过小，可能打包失败" 'ERROR'; exit 1 }

$local = Join-Path $OutDir "sdcard_$tag.tar"
Write-Log "拉取到 $local"
& $script:Adb pull $tar $local 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Log "  $_" }

if (Test-Path $local) {
    $h = Get-FileSha256 $local
    Write-Log "sha256: $h"
    "$h  sdcard_$tag.tar" | Add-Content (Join-Path $OutDir 'sha256.txt') -Encoding utf8
}

Write-Log "清理设备端 tar"
& $script:Adb shell "rm -f $tar" 2>&1 | Out-Null

Write-Log "备份完成: $local"
