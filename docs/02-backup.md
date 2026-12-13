# 02 · 备份（Backup）

> 跨区刷机会格式化 `/data`。备份要做到"三份 + 一份元数据"，缺任何一份都会在恢复阶段卡住。

## 1. 要备份什么、为什么

| 备份物 | 内容 | 大小（参考） | 为什么必须 |
|---|---|---|---|
| `sdcard.tar` / 逐目录 | `/sdcard` 全部（照片、下载、Android/data） | 40 GB | 用户可见数据 |
| `data_data.tar` | `/data/data`（app 私有数据：登录态、聊天库、游戏存档） | 57 GB | 不备份就彻底丢 |
| `partitions_orig/` | 关键分区镜像（boot/vbmeta/abl/efisp…） | 0.4 GB | 救砖底牌 |
| `meta/` | 包名清单、版本号、属性快照、哈希 | KB | 恢复时按包名匹配 uid |

## 2. `/sdcard` 备份

**坑 1**：`adb pull` 遇到中文目录名会报 `Illegal byte sequence`（adb 的 UTF-8 处理 bug）。
**解法**：逐目录 pull，或改成设备端打 tar 再拉。

```bash
# 设备端打包（推荐，避免文件名编码问题）
adb shell "cd /sdcard && tar -cf /data/local/tmp/sdcard.tar ."
adb pull /data/local/tmp/sdcard.tar .
```

**坑 2**：`tar` 报 `Required key not available`。
**根因**：CE 存储锁着（锁屏）。
**解法**：解锁屏幕后再打包。

**坑 3**：直接 `adb pull /sdcard` 时如果锁屏，会得到空目录或乱码目录名（`-UR7cAAAAAB_...`）。

## 3. `/data/data` 备份（需要 root）

```bash
adb shell "su -c 'tar -cf /data/local/tmp/data_data.tar -C / data/data'"
adb pull /data/local/tmp/data_data.tar .
```

**坑 4**：传输中途 kill 掉 root 的 tar 进程 → **内核 panic**（`sysrq_trigwarmd_crash`）→ 重启。
**解法**：不要中断；用 `adb pull` 而不是在设备上边打包边处理。

**坑 5**：tar 默认**不保存 SELinux 标签**（toybox tar 无 `--selinux`），所以恢复时必须重新 `chcon`（见 docs/07）。

## 4. 分区镜像（救砖底牌）

至少要拿到这些分区的原厂镜像（从**当前固件包**里解，而不是从设备上 dd，dd 有读到不一致数据的风险）：

```
boot.img  init_boot.img  vendor_boot.img  dtbo.img
vbmeta.img  vbmeta_system.img  vbmeta_vendor.img
abl.img  xbl.img  xbl_config.img  tz.img  hyp.img  devcfg.img
aop.img  qupfw.img  uefi.img  keymaster.img  efisp(通常为空)
```

固件包解包见 docs/06 的 `payload_dumper` 用法。

## 5. 元数据（恢复阶段的索引）

```powershell
mkdir meta
adb shell "pm list packages -f"            > meta\packages_all.txt
adb shell "pm list packages -3"            > meta\packages_3rd.txt
adb shell "pm list packages -U"            > meta\packages_uid.txt
adb shell "settings list secure"           > meta\settings_secure.txt
adb shell "settings list system"           > meta\settings_system.txt
adb shell "settings list global"           > meta\settings_global.txt
adb shell "dumpsys package | Out-File meta\packages_dump.txt"
adb shell "getprop"                        > meta\getprop.txt
```

`packages_uid.txt` 是恢复时最有用的一份（`package:com.xxx uid:10437`）。

## 6. 校验

```powershell
Get-FileHash *.tar -Algorithm SHA256 | Format-Table
```

把结果写进 `meta\sha256.txt`。恢复前再算一遍对比 —— 备份文件损坏是最常见的"恢复失败"根因。

## 7. 备份完成的判定

- [ ] `sdcard` 备份文件数 ≈ 设备上文件数
- [ ] `data_data.tar` 大小与 `du -sh /data/data` 同量级
- [ ] 关键分区镜像齐了（22 个左右）
- [ ] `meta/` 五份文本齐全
- [ ] sha256 全部记录
- [ ] **备份在另一块物理磁盘上**（刷机失败时同一块盘可能一起完蛋）
