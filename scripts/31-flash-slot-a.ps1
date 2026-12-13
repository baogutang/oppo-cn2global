# 31-flash-slot-a.ps1 —— 把 payload 解出的镜像刷进【当前活动槽位】（关键：不要刷两个槽）
# 用法: pwsh -File scripts/31-flash-slot-a.ps1 -ImgDir D:\fw\out\img [-DryRun]
param(
    [Parameter(Mandatory=$true)][string]$ImgDir,
    [switch]$DryRun
)
. "$PSScriptRoot\lib\common.ps1"

Write-Log "==== flash images (active slot only) ===="
if (-not (Test-Path $ImgDir)) { Write-Log "镜像目录不存在: $ImgDir" 'ERROR'; exit 1 }

$null = Get-FastbootPath
$devs = (& $script:Fastboot devices 2>&1) -join "`n"
if ($devs -notmatch 'fastboot') { Write-Log "fastboot 里没有设备。先 adb shell reboot fastboot 或 adb reboot bootloader" 'ERROR'; exit 1 }

$slot = ((& $script:Fastboot getvar current-slot 2>&1) -join ' ') -replace '.*current-slot:\s*',''
$slot = ($slot -split '\s+')[0]
Write-Log "current-slot = $slot"

$isUserspace = ((& $script:Fastboot getvar is-userspace 2>&1) -join ' ') -match 'yes'
Write-Log "is-userspace(fastbootd) = $isUserspace"

# 可见分区表
$all = (& $script:Fastboot getvar all 2>&1) -join "`n"
$parts = @{}
foreach ($m in [regex]::Matches($all, 'partition-type:([A-Za-z0-9_\-]+):')) { $parts[$m.Groups[1].Value] = $true }
Write-Log "可见分区数: $($parts.Count)"

$images = Get-ChildItem $ImgDir -Filter *.img | Sort-Object Length -Descending
Write-Log "待刷镜像: $($images.Count) 个"

$fail = @()
foreach ($img in $images) {
    $base = [IO.Path]::GetFileNameWithoutExtension($img.Name)
    $target = $null
    if ($parts.ContainsKey("${base}_$slot")) { $target = "${base}_$slot" }
    elseif ($parts.ContainsKey($base)) { $target = $base }
    if (-not $target) { Write-Log ("SKIP {0}（分区表里没有）" -f $img.Name) 'WARN'; continue }

    if ($DryRun) { Write-Log ("[dry] fastboot flash {0} {1}" -f $target, $img.Name); continue }

    $out = (& $script:Fastboot flash $target $img.FullName 2>&1) -join ' '
    if ($out -match 'FAILED|error') {
        $s = ($out -replace '\s+', ' ')
        Write-Log ("FAIL {0} -> {1} : {2}" -f $img.Name, $target, $s.Substring(0, [Math]::Min(160, $s.Length))) 'ERROR'
        $fail += $target
    } else {
        Write-Log ("OK   {0} -> {1}" -f $img.Name, $target)
    }
}

if ($fail.Count -gt 0) {
    Write-Log "失败分区: $($fail -join ', ')" 'ERROR'
    Write-Log "常见原因：super 容量不足（刷了双槽）。先腾空间：" 'WARN'
    foreach ($f in $fail) {
        $b = $f -replace "_$slot$", "_b"
        Write-Log "  fastboot delete-logical-partition $b"
    }
    exit 1
}

Write-Log "全部刷完。下一步："
Write-Log "  fastboot -w            # 清数据（随后进 stock recovery 再格式化一次 data）"
Write-Log "  fastboot reboot"
