# lib/common.ps1 —— 公共函数：adb 探测、日志、重试
# 用法: . "$PSScriptRoot\lib\common.ps1"

$ErrorActionPreference = 'Continue'
$script:RepoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$script:LogDir   = Join-Path $script:RepoRoot 'logs'
if (-not (Test-Path $script:LogDir)) { New-Item -ItemType Directory -Force $script:LogDir | Out-Null }

function Get-AdbPath {
    $c = Get-Command adb -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    foreach ($p in @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
                     "$env:ProgramFiles\platform-tools\adb.exe",
                     'D:\projects\tools\platform-tools\adb.exe')) {
        if (Test-Path $p) { return $p }
    }
    throw "adb 未找到。请安装 platform-tools 或把它放进 PATH。"
}

function Get-FastbootPath {
    $c = Get-Command fastboot -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $adb = Get-AdbPath
    $fb = Join-Path (Split-Path $adb) 'fastboot.exe'
    if (Test-Path $fb) { return $fb }
    throw "fastboot 未找到。"
}

$script:Adb = Get-AdbPath
$script:Fastboot = Get-FastbootPath

function Write-Log {
    param([string]$Message, [string]$Level = 'INFO', [string]$File = 'run.log')
    $line = "{0} [{1}] {2}" -f (Get-Date -Format 'HH:mm:ss'), $Level, $Message
    Write-Host $line
    Add-Content -Path (Join-Path $script:LogDir $File) -Value $line -Encoding utf8
}

function Get-DeviceSerial {
    $out = & $script:Adb devices 2>&1
    $d = $out | Where-Object { $_ -match '^\S+\s+device$' } | Select-Object -First 1
    if (-not $d) { throw "没有处于 device 状态的 adb 设备。" }
    return ($d -split '\s+')[0]
}

function Wait-ForDevice {
    param([int]$TimeoutSec = 120)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        $out = (& $script:Adb devices 2>&1) -join "`n"
        if ($out -match '\sdevice$') { return $true }
        Start-Sleep -Seconds 3
    }
    return $false
}

function Wait-ForBootCompleted {
    param([int]$TimeoutSec = 240)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
        $v = (& $script:Adb shell getprop sys.boot_completed 2>&1) -join ''
        if ($v.Trim() -eq '1') { return $true }
        Start-Sleep -Seconds 5
    }
    return $false
}

function Get-Prop { param([string]$Name)
    ((& $script:Adb shell getprop $Name 2>&1) -join '').Trim()
}

function Assert-UnlockedScreen {
    $k = (& $script:Adb shell 'dumpsys window' 2>&1) -join "`n"
    if ($k -match 'isKeyguardShowing=true') {
        Write-Log "屏幕处于锁屏状态，/sdcard 可能不可用。请解锁后重试。" 'WARN'
        return $false
    }
    return $true
}

function Invoke-AdbPush {
    param([string]$Local, [string]$Remote)
    Write-Log "push $Local -> $Remote"
    $r = & $script:Adb push $Local $Remote 2>&1
    Write-Log (($r | Select-Object -Last 1) -join ' ')
    return ($LASTEXITCODE -eq 0)
}

function Get-FileSha256 { param([string]$Path)
    (Get-FileHash -Path $Path -Algorithm SHA256).Hash
}
