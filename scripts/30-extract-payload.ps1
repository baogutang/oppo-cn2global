# 30-extract-payload.ps1 —— 从 OTA zip 里解出 payload.bin 并校验目标机型
# 用法: pwsh -File scripts/30-extract-payload.ps1 -Zip "D:\fw\xxx.zip" [-OutDir D:\fw\out] [-Partitions my_stock,system]
param(
    [Parameter(Mandatory=$true)][string]$Zip,
    [string]$OutDir,
    [string]$Partitions
)
. "$PSScriptRoot\lib\common.ps1"

if (-not (Test-Path $Zip)) { Write-Log "固件不存在: $Zip" 'ERROR'; exit 1 }
if (-not $OutDir) { $OutDir = Join-Path (Split-Path $Zip) 'extracted' }
New-Item -ItemType Directory -Force $OutDir | Out-Null

Write-Log "==== extract payload ===="
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($Zip)
try {
    Write-Log "--- zip 内容 ---"
    $z.Entries | ForEach-Object { Write-Log ("  {0,-40} {1,14:N0}" -f $_.FullName, $_.Length) }

    # 1) 元数据：校验机型
    $md = $z.Entries | Where-Object { $_.FullName -eq 'META-INF/com/android/metadata' }
    if ($md) {
        $sr = New-Object IO.StreamReader($md.Open()); $text = $sr.ReadToEnd(); $sr.Close()
        $text -split "`n" | Where-Object { $_ -match 'pre-device|version_name|post-security|ota-type|patch_type' } |
            ForEach-Object { Write-Log ("  meta: " + $_.Trim()) }
        $preDevice = ($text -split "`n" | Where-Object { $_ -match '^pre-device=' }) -replace 'pre-device=',''
        if ($preDevice) {
            $cur = ((& $script:Adb shell getprop ro.boot.prjname 2>&1) -join '').Trim()
            Write-Log "pre-device=$($preDevice.Trim()) / 设备 prjname=$cur"
            if ($cur -and $preDevice.Trim() -ne $cur) {
                Write-Log "pre-device 与设备不一致 —— 不要刷这个包" 'ERROR'
                exit 1
            }
        }
    }

    # 2) payload_properties.txt
    $pp = $z.Entries | Where-Object { $_.FullName -eq 'payload_properties.txt' }
    if ($pp) {
        $sr = New-Object IO.StreamReader($pp.Open()); $props = $sr.ReadToEnd(); $sr.Close()
        Write-Log "--- payload_properties ---"
        $props -split "`n" | Where-Object { $_ -match '\S' } | ForEach-Object { Write-Log ("  " + $_.Trim()) }
    }

    # 3) 抽 payload.bin
    $e = $z.Entries | Where-Object { $_.FullName -eq 'payload.bin' }
    if (-not $e) { Write-Log "zip 里没有 payload.bin" 'ERROR'; exit 1 }
    $dst = Join-Path $OutDir 'payload.bin'
    if (Test-Path $dst) {
        Write-Log "payload.bin 已存在，跳过解压（如需重解请先删除）"
    } else {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dst, $true)
        $sw.Stop()
        Write-Log ("payload.bin 已解出: {0:N0} 字节, {1:N1}s" -f (Get-Item $dst).Length, $sw.Elapsed.TotalSeconds)
    }
} finally { $z.Dispose() }

# 4) 调 payload_dumper（注意：包没有 __main__，必须用 exe）
$pdExe = Get-ChildItem "$env:USERPROFILE\.dsh" -Filter payload_dumper.exe -Recurse -ErrorAction SilentlyContinue |
         Select-Object -First 1
if (-not $pdExe) {
    $c = Get-Command payload_dumper -ErrorAction SilentlyContinue
    if ($c) { $pdExe = Get-Item $c.Source }
}
if (-not $pdExe) {
    Write-Log "payload_dumper 未找到。安装: python -m pip install payload_dumper（然后用 Scripts\\payload_dumper.exe）" 'ERROR'
    exit 1
}

$imgOut = Join-Path $OutDir 'img'
New-Item -ItemType Directory -Force $imgOut | Out-Null
# 注意：不要用 $args（PowerShell 自动变量）
$pdArgs = @('--out', $imgOut)
if ($Partitions) { $pdArgs += @('--partitions', $Partitions) }
$pdArgs += (Join-Path $OutDir 'payload.bin')

Write-Log "运行 payload_dumper $(if($Partitions){"(仅 $Partitions)"})"
& $pdExe.FullName @pdArgs 2>&1 | Select-Object -Last 20 | ForEach-Object { Write-Log "  $_" }

Write-Log "--- 解出的镜像 ---"
Get-ChildItem $imgOut -Filter *.img | Sort-Object Length -Descending |
    ForEach-Object { Write-Log ("  {0,-28} {1,12:N0}" -f $_.Name, $_.Length) }

Write-Log "完成: $imgOut"
