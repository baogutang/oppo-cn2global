# 01 · 前置检查（Preflight）

> 目标：在动手之前把"设备身份、工具链、驱动、固件版本、ARB 状态"全部确认并记录下来。
> **这一步省掉的每一分钟，后面都会用一小时还。**

## 1. 确认设备身份

```powershell
adb devices -l
adb shell getprop ro.product.name        # 期望 CPH2841 或 PMA110
adb shell getprop ro.boot.prjname        # 期望 OP627CL1（硬件代号，永远不变）
adb shell getprop ro.build.display.id    # 如 CPH2841_16.0.9.403(EX01)
adb shell getprop ro.build.version.oplusrom
adb shell uname -r                       # 内核版本，决定能用哪个 root 方案
adb shell getprop ro.boot.verifiedbootstate   # green=未解锁 / orange=已解锁
adb shell getprop ro.boot.flash.locked        # 0=已解锁 / 1=已锁
```

**记录到文件**（后面每步都要对照）：

```powershell
$meta = @{}
foreach ($p in 'ro.product.name','ro.boot.prjname','ro.build.display.id',
               'ro.build.version.oplusrom','ro.boot.verifiedbootstate','ro.boot.flash.locked') {
  $meta[$p] = (adb shell getprop $p) -join ''
}
$meta | ConvertTo-Json | Set-Content meta\device.json
```

## 2. 记录 ARB / 回滚信息

ARB 是"只能升不能降"的熔丝。跨区前必须知道自己在哪一档：

```powershell
adb shell getprop ro.build.version.security_patch
adb shell getprop ro.vendor.build.security_patch
# 记录当前完整版本号；后续只允许刷 >= 这个版本号的固件
```

## 3. 工具链

| 工具 | 用途 | 备注 |
|---|---|---|
| platform-tools（adb/fastboot） | 全流程 | 版本要支持 `--bypass-low-target-sdk-block`（34+） |
| payload_dumper（Python） | 解 OTA 的 payload.bin | `pip install payload_dumper` |
| 原厂固件 | 刷机/救砖 | 全量包 `payload.bin` 格式 |
| 驱动 | Windows 认设备 | 见下 |

## 4. Windows 驱动（最大的坑之一）

设备在不同模式下的 USB ID 不同：

| 模式 | VID/PID | 需要 |
|---|---|---|
| 正常系统（adb） | `VID_22D9` / `VID_18D1` | 通用 ADB 驱动 |
| bootloader fastboot | `VID_18D1&PID_4EE0` | Android Bootloader Interface |
| **fastbootd（userspace）** | `VID_18D1&PID_D00D` | **需要单独装 inf**，否则 `fastboot devices` 空 |
| EDL（9008） | `VID_05C6&PID_9008` | Qualcomm HS-USB QDLoader |

装驱动被拒（`The hash for the file is not present in the specified catalog file`）时：

```powershell
# 临时开启测试签名模式（需要重启）
bcdedit /set testsigning on
# 重启后
pnputil /add-driver android_winusb_f9u.inf /install
# 用完可以关掉
bcdedit /set testsigning off
```

**验证点**：`fastboot devices` 在 bootloader 和 fastbootd 下都能列出设备。

## 5. 电池与线材

- 电量 ≥ 60%，全程插线；
- 用**原装或认证的 USB 3 线**，劣质线在刷 10 GB 镜像时会掉设备（表现为 `Write to device failed (no link)`）。

## 6. 屏幕解锁状态（FBE 相关）

```powershell
adb shell dumpsys window | findstr isKeyguardShowing   # true = 锁屏中
adb shell settings put global stay_on_while_plugged_in 7   # 插电常亮，防中途锁屏
```

锁屏状态下 `/sdcard` 不可用，备份会失败并报 `remote couldn't create file: No such file or directory`。

## 7. 检查清单（打印出来逐项打勾）

- [ ] `prjname` 与固件 `pre-device` 一致
- [ ] 记录当前完整版本号（后续只升不降）
- [ ] `verifiedbootstate` / `flash.locked` 已记录
- [ ] adb + fastboot + fastbootd 三种模式驱动都通
- [ ] 电量 ≥ 60%，原装线
- [ ] 屏幕已解锁、已设插电常亮
- [ ] 至少 150 GB 可用磁盘（备份 + 解包）
