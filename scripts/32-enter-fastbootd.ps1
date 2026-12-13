# 32-enter-fastbootd.ps1 —— 进入 fastbootd（userspace fastboot），并确认驱动/状态可用
# 用法: pwsh -File scripts/32-enter-fastbootd.ps1 [-TimeoutSec 120]
#
# 为什么用它: 很多 OPPO 固件的 bootloader-fastboot 窗口极短，
#            而 fastbootd 稳定，且能刷逻辑分区（system/product/…，fastboot 不行）。
param([int]$TimeoutSec = 120)
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== enter fastbootd ===="
$null = Get-DeviceSerial

Write-Log "发送 reboot fastboot"
& $script:Adb shell 'reboot fastboot' 2>&1 | Out-Null

$sw = [Diagnostics.Stopwatch]::StartNew()
$ok = $false
while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
    $out = (& $script:Fastboot devices 2>&1) -join "`n"
    if ($out -match 'fastboot') { $ok = $true; break }
    Start-Sleep -Seconds 3
}

if (-not $ok) {
    Write-Log "没有出现 fastboot 设备。检查：" 'ERROR'
    Write-Log "  1) 设备管理器里是否有 'Android Bootloader Interface'（VID_18D1&PID_D00D 需要单独驱动）"
    Write-Log "  2) 是否需要先 adb reboot bootloader 再 fastboot reboot fastboot"
    exit 1
}

Write-Log "fastbootd 已就绪"
$var = ((& $script:Fastboot getvar is-userspace 2>&1) -join ' ')
Write-Log ($var -replace '\s+', ' ')
$slot = ((& $script:Fastboot getvar current-slot 2>&1) -join ' ')
Write-Log ($slot -replace '\s+', ' ')

Write-Log "现在可以跑 scripts/31-flash-slot-a.ps1 -ImgDir <镜像目录>"
