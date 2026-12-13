# 05 · 国行 → 国际版（跨区刷机）

> 前提：已完成 docs/01（检查）、docs/02（备份）、docs/03（解锁）。
> **必须解锁** —— 跨区固件与当前设备的区域签名链不匹配。

## 1. 两个概念先分清

| 路径 | 用什么 | 什么时候用 |
|---|---|---|
| **A. Recovery Flasher（推荐）** | 社区整合包，`adb sideload` 跑批处理 | 首次跨区，最省事 |
| **B. 手动 payload 刷机** | 解 OTA 包 → fastboot/fastbootd 逐分区刷 | 整合包没有对应版本，或要精确控制 |

## 2. 路径 A：Recovery Flasher

```powershell
# 1) 进 stock recovery（有的版本 recovery 里没有 adb，需先刷社区 recovery）
adb reboot recovery

# 2) 关键：必须是 sideload 状态，不是 recovery 状态
adb devices            # 期望看到 "<serial>  sideload"
adb sideload "Recovery Flasher XXX.zip"
```

**坑 1**：`adb: sideload connection failed: closed`
→ minadbd 卡死。重启 recovery，**从 recovery UI 里主动进入 sideload**，再 `adb sideload`。

**坑 2**：`ERROR: Use ADB sideload or USB OTG, not internal storage`
→ 包会检查执行路径。放在 `/data` 下执行会被拒，**必须走 sideload**。

**坑 3**：刷完开机循环（黄警告 → 重启 → recovery）
→ **`/data` 没被正确格式化**。进 stock recovery 执行「格式化 data / Wipe data」，然后重启。
在 fastboot 里 `-w` 只擦除不解 FBE 结构，OPPO 需要 recovery 建目录。

## 3. 路径 B：手动刷 payload

### 3.1 解包

```powershell
# 从 OTA zip 里取出 payload.bin（通常是 store 模式，几秒）
python -m pip install payload_dumper
# 注意：payload_dumper 包没有 __main__，要用 Scripts\payload_dumper.exe
C:\…\Scripts\payload_dumper.exe --out out\ payload.bin
# 只要部分分区时：
C:\…\Scripts\payload_dumper.exe --out out\ --partitions my_stock,my_product,system_ext payload.bin
```

### 3.2 校验目标机型

```powershell
# payload_properties.txt / META-INF/com/android/metadata 里必须有：
#   pre-device=<你的 prjname，如 OP627CL1>
#   ota-type=AB
```

`pre-device` 不匹配 → **不要刷**。

### 3.3 进 fastbootd 再刷

```powershell
adb shell reboot fastboot
fastboot getvar is-userspace      # 期望 yes
fastboot getvar current-slot      # 记下 a 或 b
```

### 3.4 只刷当前槽位

```powershell
# 每个镜像：如果存在 <name>_a 就刷 _a，否则刷 <name>
fastboot flash boot_a boot.img
fastboot flash system_a system.img
...
```

**坑 4**：`Not enough space to resize partition`
→ 你把两个槽位都刷了（super 容量翻倍）。**只刷当前槽位**；
如果之前已经污染，先腾空间：

```powershell
fastboot delete-logical-partition my_stock_b
fastboot delete-logical-partition product_b
fastboot delete-logical-partition system_b
# … 然后重试失败的那个分区
```

### 3.5 清数据并重启

```powershell
fastboot -w
fastboot reboot
```

`-w` 之后仍建议进 stock recovery 格式化一次 data（见坑 3）。

## 4. 验证

```powershell
adb shell getprop ro.product.name          # 期望新区域的型号（如 CPH2841）
adb shell getprop ro.build.display.id      # 期望目标版本
adb shell getprop ro.boot.verifiedbootstate # orange（仍解锁）
```

## 5. 跨区后你会失去什么

| 项目 | 说明 |
|---|---|
| 原区域云服务 | 部分（云相册/云备份/钱包）绑定区域，跨区后不可用 |
| 原区域应用市场的完整目录 | 新区域商店只给本区域应用 |
| 保修判定 | 解锁 + 跨区会被判定为非原厂状态 |
| 部分本地化功能 | 交通卡、门禁卡、本地金融合作 |

## 6. 想换回原区域？

**只能往"同版本或更高"刷**（ARB 限制）。所以策略是：**先升到高版本，两边同档，之后随便换。**
