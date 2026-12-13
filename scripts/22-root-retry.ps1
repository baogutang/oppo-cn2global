# 22-root-retry.ps1 —— CVE-99491 + KernelSU 自动重试（每次尝试前重启，因为 exp 会 PARKED）
# 用法: pwsh -File scripts/22-root-retry.ps1 [-Rounds 5]
#
# 前置:
#   adb push exp profile.json ko-syms.txt kernelsu.ko ksud /data/local/tmp/cve99491/
#   adb install -r -g KernelSU.apk
param([int]$Rounds = 5)
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== root retry (CVE-99491 + KSU) ===="
$null = Get-DeviceSerial
Write-Log ("kernel: " + ((& $script:Adb shell uname -r 2>&1) -join '').Trim())

for ($n = 1; $n -le $Rounds; $n++) {
    Write-Log "--- round $n / $Rounds ---"

    # 1) 先确认设备在线，然后重启（清掉上一轮的 PARKED 锚点）
    & $script:Adb reboot 2>&1 | Out-Null
    Start-Sleep -Seconds 8
    & $script:Adb wait-for-device 2>$null | Out-Null
    if (-not (Wait-ForBootCompleted -TimeoutSec 300)) {
        Write-Log "等待开机超时，跳过本轮" 'WARN'
        continue
    }
    Write-Log "boot_completed=1"

    # 2) 跑 exp
    $out = (& $script:Adb shell "cd /data/local/tmp/cve99491 && ./exp --ksu --syms ./ko-syms.txt" 2>&1) -join "`n"
    $tail = ($out -split "`n" | Where-Object { $_ -match '\S' } | Select-Object -Last 6) -join ' | '
    Write-Log "exp: $tail"

    # 3) 验证
    Start-Sleep -Seconds 2
    $id = (& $script:Adb shell 'su -c id' 2>&1) -join ' '
    if ($id -match 'uid=0') {
        Write-Log "ROOT OK: $($id -replace '\s+',' ')" 
        'ROOT_OK' | Set-Content (Join-Path $script:LogDir 'root_ok.flag') -Encoding utf8
        Write-Log "下一步建议：立刻关闭安装校验 / 设插电常亮（见 docs/04 §4）"
        exit 0
    }
    Write-Log "本轮未成功: $($id -replace '\s+',' ')" 'WARN'
}

Write-Log "全部 $Rounds 轮未成功。检查 profile.json 的内核 release 是否与设备一致。" 'ERROR'
exit 1
