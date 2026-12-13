# 03 · 解锁 Bootloader

> **这一步会清空数据，且不可逆地改变保修判定。** 先读完再动手。
> 目标：`ro.boot.verifiedbootstate=orange`、`ro.boot.flash.locked=0`。

## 1. 原理

```
XBL → ABL → (efisp 里的 GBL payload) → boot
```

- OPPO 国行在 ABL 里禁用了 `fastboot flashing unlock`（返回 `Unrecognized command`）。
- 社区方案：**用与当前固件严格匹配的 GBL payload 覆盖 `efisp` 分区**，让 ABL 进入一个允许 `oem oem-unlock-toggle` 的 GBL 环境。
- **payload 与固件版本必须完全匹配**。不匹配的表现就是 `fastboot flashing unlock` → `Unrecognized command`。

## 2. 前置

- 已按 docs/01 完成检查；
- 已按 docs/02 完成备份；
- 已知当前完整版本号（用于选 payload）。

## 3. 获取匹配的 payload

payload 由社区维护，键是：

```
<内核版本> / <oplusrom 版本> → abl.img + mode2-fb.efi（或等价命名）
```

例如本项目用到的一组：

```
abl.img        278,328 B   sha256 4AD7F1DB0C92F0A358E28BF18170A205…
mode2-fb.efi   1,507,864 B sha256 7E696C2AF4DA1327D8FAB4F1B72A4A1E…
```

**校验哈希**，不要用来源不明的 payload（它会被写进引导链）。

## 4. 执行

```powershell
# 4.1 进 bootloader（注意：有的固件下 fastboot 窗口很短）
adb reboot bootloader
fastboot devices                       # 必须能看到设备

# 4.2 写入两者的对应分区
fastboot flash abl    abl.img
fastboot flash efisp  mode2-fb.efi
fastboot reboot-bootloader

# 4.3 进入 GBL 环境
#     开机后手机会震动一次 —— 在震动瞬间按住【音量+】，进入 GBL 菜单
#     （错过就重复 4.2 之后的 reboot-bootloader）

# 4.4 在 GBL 里切换解锁开关
fastboot oem oem-unlock-toggle
# 期望输出包含 OEM UNLOCK ALLOWED

# 4.5 正式解锁
fastboot flashing unlock
# 设备上会出现确认界面，用音量键选 "UNLOCK" + 电源键确认
```

> **节奏很重要**：`oem-unlock-toggle` 是一次性的 —— 如果先重启再去 toggle，
> 开关会复位，`flashing unlock` 又会回到 `Unrecognized command`。
> 顺序必须是 **reboot-bootloader → 音量+ 进 GBL → toggle → unlock**，中间不要断电或重启。

## 5. 验证

```powershell
fastboot getvar unlocked         # 期望 yes
fastboot reboot
adb shell getprop ro.boot.verifiedbootstate    # 期望 orange
adb shell getprop ro.boot.flash.locked         # 期望 0
```

## 6. 坑

| 症状 | 根因 | 解法 |
|---|---|---|
| `fastboot flashing unlock` → `Unrecognized command` | payload 与固件不匹配 | 换匹配版本的 payload |
| `adb reboot bootloader` 后 `fastboot devices` 空，几秒后回到系统 | 该固件 ABL 的 fastboot 窗口很短 | 用后台常驻的 `fastboot flash`（它会等设备），或写 `misc=boot-fastboot`（需 root） |
| 解锁后开机出现黄色警告 | 正常现象 | 无法关闭，除非回锁 |
| 解锁后开机循环 | `/data` 与新固件不兼容 | 进 stock recovery 格式化 data |

## 7. 回锁（风险自负）

只在**所有分区都已还原为官方签名镜像**时才考虑：

```powershell
fastboot flashing lock
```

回锁会再清一次数据；校验不过会无法开机（可以再解锁救回来，但又清一次数据）。
**如果你后续还要刷机、root、改分区，就不要回锁。**

## 8. 解锁后的"新常态"

- 每次开机黄色警告 5 秒；
- 部分金融/银行 App 会检测到 `verifiedbootstate=orange` 并限制功能；
- OTA 仍可升级（官方 OTA 不校验 bootloader 锁状态），但**不要手动 `flash` 未签名镜像到 boot**，那会破坏 AVB 链。
