# 00-preflight.ps1 —— 前置检查：设备身份 / 版本 / 解锁状态 / 屏幕锁 / 工具链
# 用法: pwsh -File scripts/00-preflight.ps1
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== preflight ===="

$serial = Get-DeviceSerial
Write-Log "serial: $serial"

$props = @{}
foreach ($p in 'ro.product.name','ro.product.model','ro.boot.prjname','ro.build.display.id',
               'ro.build.version.oplusrom','ro.build.version.sdk','ro.build.version.security_patch',
               'ro.boot.verifiedbootstate','ro.boot.flash.locked',$null) {
    if (-not $p) { continue }
    $props[$p] = Get-Prop $p
}
$props['uname'] = ((& $script:Adb shell uname -r 2>&1) -join '').Trim()

Write-Log "--- 设备身份 ---"
$props.GetEnumerator() | Sort-Object Name | ForEach-Object { Write-Log ("  {0} = {1}" -f $_.Key, $_.Value) }

# 关键检查
$fail = @()
if ($props['ro.boot.prjname'] -notmatch 'OP6\d') { $fail += "prjname 不符合预期（$($props['ro.boot.prjname'])），请确认机型" }
if ($props['ro.boot.verifiedbootstate'] -eq 'green') { Write-Log "bootloader 未解锁（绿色）。跨区刷机需要先解锁。" 'WARN' }
else { Write-Log "bootloader 已解锁（orange）" }

$kd = (& $script:Adb shell 'dumpsys window' 2>&1) -join "`n"
if ($kd -match 'isKeyguardShowing=true') { Write-Log "屏幕已锁定：备份/恢复 /sdcard 前必须解锁" 'WARN' }
else { Write-Log "屏幕已解锁" }

$free = ((& $script:Adb shell 'df -h /data' 2>&1) -join "`n")
Write-Log "--- /data ---`n$free"

# 工具链
Write-Log "adb     : $script:Adb"
Write-Log "fastboot: $script:Fastboot"
# 定向查找，不要递归整个用户目录（那会扫几十万文件）
$pdCandidates = @(
    (Get-Command payload_dumper.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1),
    "$env:USERPROFILE\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\Scripts\payload_dumper.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python312\Scripts\payload_dumper.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python311\Scripts\payload_dumper.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

if ($pdCandidates) { Write-Log "payload_dumper: $pdCandidates" }
else { Write-Log "payload_dumper 未找到（需要时: python -m pip install payload_dumper，然后调用 Scripts\payload_dumper.exe）" 'WARN' }

# 落盘
$meta = Join-Path $script:RepoRoot 'meta'
if (-not (Test-Path $meta)) { New-Item -ItemType Directory -Force $meta | Out-Null }
$props | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $meta 'device.json') -Encoding utf8
Write-Log "已写出 meta/device.json"

if ($fail.Count -gt 0) {
    $fail | ForEach-Object { Write-Log $_ 'ERROR' }
    exit 1
}
Write-Log "preflight OK"
