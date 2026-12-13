# 11-backup-data.ps1 —— 备份 /data/data（需要 root）与元数据
# 用法: pwsh -File scripts/11-backup-data.ps1 [-OutDir D:\backup\data]
param([string]$OutDir = (Join-Path $env:USERPROFILE 'oppo-backup'))
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== backup /data/data + meta ===="
$null = Get-DeviceSerial
New-Item -ItemType Directory -Force $OutDir | Out-Null
New-Item -ItemType Directory -Force (Join-Path $OutDir 'meta') | Out-Null

# 0) 探测 root
$id = (& $script:Adb shell 'su -c id' 2>&1) -join ' '
if ($id -notmatch 'uid=0') {
    Write-Log "没有 root。只能备份元数据；/data/data 需要 root（见 docs/04）。" 'WARN'
} else {
    Write-Log "root OK: $($id -replace '\s+',' ')"
    $tag = Get-Date -Format 'yyyyMMdd_HHmm'
    $tar = "/data/local/tmp/data_data_$tag.tar"

    Write-Log "设备端打包 /data/data（不要中断，中断可能触发内核 panic）"
    & $script:Adb shell "su -c 'tar -cf $tar -C / data/data'" 2>&1 | Select-Object -Last 2 | ForEach-Object { Write-Log "  $_" }

    $size = ((& $script:Adb shell "su -c 'stat -c %s $tar'" 2>&1) -join '').Trim()
    Write-Log "tar 大小: $size 字节"

    $local = Join-Path $OutDir "data_data_$tag.tar"
    Write-Log "拉取（大文件，耐心等）"
    & $script:Adb pull $tar $local 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Log "  $_" }

    if (Test-Path $local) {
        $h = Get-FileSha256 $local
        Write-Log "sha256: $h"
        "$h  data_data_$tag.tar" | Add-Content (Join-Path $OutDir 'sha256.txt') -Encoding utf8
    }
    & $script:Adb shell "su -c 'rm -f $tar'" 2>&1 | Out-Null
}

# 元数据
$meta = Join-Path $OutDir 'meta'
$jobs = @{
    'packages_all.txt'      = 'pm list packages -f'
    'packages_3rd.txt'      = 'pm list packages -3'
    'packages_uid.txt'      = 'pm list packages -U'
    'settings_secure.txt'   = 'settings list secure'
    'settings_system.txt'   = 'settings list system'
    'settings_global.txt'   = 'settings list global'
    'getprop.txt'           = 'getprop'
}
foreach ($k in $jobs.Keys) {
    Write-Log "采集 $k"
    (& $script:Adb shell $jobs[$k] 2>&1) | Set-Content (Join-Path $meta $k) -Encoding utf8
}

Write-Log "备份目录: $OutDir"
Write-Log "完成"
