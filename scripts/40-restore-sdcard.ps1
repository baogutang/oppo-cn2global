# 40-restore-sdcard.ps1 —— 恢复 /sdcard（必须先解锁屏幕，否则 FBE 未解密）
# 用法: pwsh -File scripts/40-restore-sdcard.ps1 -Backup D:\backup\sdcard_20261213.tar
param([Parameter(Mandatory=$true)][string]$Backup)
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== restore /sdcard ===="
if (-not (Test-Path $Backup)) { Write-Log "备份不存在: $Backup" 'ERROR'; exit 1 }
$null = Get-DeviceSerial

# 1) 解锁检查（关键）
if (-not (Assert-UnlockedScreen)) {
    Write-Log "请在手机上解锁屏幕，然后重跑本脚本。" 'ERROR'
    exit 1
}
$ls = ((& $script:Adb shell 'ls /sdcard' 2>&1) -join "`n")
if ($ls -notmatch 'DCIM|Android|Download') {
    Write-Log "/sdcard 未正常挂载（内容为空）。确认已解锁。" 'ERROR'
    exit 1
}
Write-Log "/sdcard 已挂载"

# 2) 常亮，防止中途锁屏
& $script:Adb shell 'settings put global stay_on_while_plugged_in 7' 2>&1 | Out-Null

# 3) 推 tar 到设备
$tmp = '/data/local/tmp/restore_sdcard.tar'
Write-Log "推送到设备（体积大的会久）"
& $script:Adb push $Backup $tmp 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Log "  $_" }

$srcSize = (Get-Item $Backup).Length
$dstSize = ((& $script:Adb shell "stat -c %s $tmp" 2>&1) -join '').Trim()
Write-Log "本地 $srcSize / 设备 $dstSize"
if ($dstSize -ne $srcSize) { Write-Log "大小不一致，推送可能被截断" 'ERROR'; exit 1 }

# 4) 解包
Write-Log "解包到 /sdcard"
& $script:Adb shell "cd /sdcard && tar -xf $tmp" 2>&1 | Select-Object -Last 3 | ForEach-Object { Write-Log "  $_" }

# 5) 刷新媒体库
& $script:Adb shell 'am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard' 2>&1 | Out-Null

# 6) 清理
& $script:Adb shell "rm -f $tmp" 2>&1 | Out-Null

# 7) 验证
$cnt = ((& $script:Adb shell 'ls /sdcard/DCIM/Camera 2>/dev/null | wc -l' 2>&1) -join '').Trim()
Write-Log "DCIM/Camera 文件数: $cnt"
Write-Log "完成（建议重启一次让媒体库重建）"
