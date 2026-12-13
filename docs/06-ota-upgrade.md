# 06 · 版本升级（OTA / 全量包）

> 场景：已经在国际版，想升到更高版本（例如 16 → 17）。
> 两条路：让系统自己 OTA，或手动刷 payload。

## 1. 先看 OTA 有没有

```powershell
# 系统更新界面一般是 Activity 保护的，shell 起不来：
adb shell am start -n com.oplus.ota/com.oplus.otaui.activity.EntryActivity
# → SecurityException: requires oplus.permission.OPLUS_COMPONENT_SAFE
# 所以：手动去 设置 → 系统更新 点「检查更新」
```

网络不通时（需要访问 OPPO 国际服务器）：

```powershell
# 让手机走电脑上的代理（电脑需已开可共享的 HTTP 代理）
adb shell settings put global http_proxy 192.168.x.x:17891
# 用完记得清掉，否则部分 App 走代理会异常
adb shell settings put global http_proxy :0
```

## 2. 全量包手动刷（推荐，可控）

### 2.1 拿包

优先官方渠道 / 可校验的镜像站。包内结构应包含：

```
payload.bin
payload_properties.txt   ← 里面有 ota_target_version / security_patch / pre-device 线索
META-INF/com/android/metadata
care_map.pb
```

`META-INF/com/android/metadata` 关键字段：

```
pre-device=OP627CL1                  ← 必须与你的 prjname 一致
version_name=CPH2841_17.0.1.200(EX01)
post-security-patch-level=2026-11-01
ota-type=AB
```

### 2.2 解包 + 刷入

见 docs/05 §3（同一套流程）。刷完同样要清 data。

## 3. 官方 update_engine 路线（理论上最干净，实践中常被拦）

```bash
# 把 payload 推到设备
adb push payload.bin /data/local/tmp/payload.bin

# 用官方更新器应用（需要 root，payload 头部字段来自 payload_properties.txt）
su -c 'update_engine_client --payload=/data/local/tmp/payload.bin --update \
  --headers="FILE_HASH=… FILE_SIZE=… METADATA_HASH=… METADATA_SIZE=…"'
```

**本项目实测失败点**：

```
Failed to get IUpdateEngine binder from service manager:
NAME_NOT_FOUND
```

但服务其实是注册的（`service list` 里有 `android.os.UpdateEngineService`）——
说明该 ROM 的 `update_engine_client` 与注册名不匹配。
**结论**：OPPO 定制 ROM 上这条路线不可靠，不要把时间花在这里，直接走 §2 的 fastboot 手动刷。

## 4. 升级前必须确认

- [ ] 新版本号 ≥ 当前版本号（ARB）
- [ ] `pre-device` 匹配
- [ ] 已备份（升级路径通常清 data）
- [ ] 已下载完整包并校验大小/哈希

## 5. 升级后常见问题

| 症状 | 原因 | 处理 |
|---|---|---|
| 开机循环 | data 未格式化 | stock recovery 格式化 data |
| 指纹/人脸失效 | 安全模块变更 | 重新录入 |
| 部分 App 闪退 | targetSdk/API 变更 | 更新 App |
| root 失效 | boot 分区被替换 | 重新执行 docs/04 |
