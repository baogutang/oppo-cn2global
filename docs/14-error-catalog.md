# 14 · 报错原文索引（Error Catalog）

> 全部来自真实会话的**逐字输出**。Ctrl+F 搜报错原文即可定位。
> 每条：原文 → 根因 → 解法（可复制）。

---

## 引导与刷机

### `fastboot flashing unlock` → `FAILED (remote: 'Unrecognized command')`
```
FAILED (remote: 'Unrecognized command')
finished. total time: 0.002s
```
**根因**：当前 ABL 不认这条命令。国行 ABL 默认禁用；社区 GBL payload 没生效或版本不匹配。
**解法**：确认 `abl.img` / `efisp` payload 与 **当前固件版本**严格匹配，重写后再 `fastboot reboot-bootloader`。
**判据**：GBL 生效时 `fastboot oem oem-unlock-toggle` 会返回含 `OEM UNLOCK ALLOWED` 的输出。

### `Not enough space to resize partition`
```
FAILED (remote: 'Not enough space to resize partition')
fastboot: error: Command failed
```
**根因**：`super` 分区容量固定；把逻辑分区刷到了两个槽位（`_a` + `_b`）。
**解法**：
```bash
fastboot getvar current-slot            # 只刷这一槽
fastboot delete-logical-partition my_stock_b
fastboot delete-logical-partition product_b
fastboot delete-logical-partition system_b
fastboot flash product_a product.img    # 重试失败项
```

### `fastboot -w` 之后仍然开机循环
```
Erasing 'userdata'   OKAY
Erase successful, but not automatically formatting.
File system type raw not supported.
```
**根因**：`-w` 只擦除块，不重建 FBE 需要的目录结构。
**解法**：进 **stock recovery** → 格式化 data → 重启。

### `ERROR: Use ADB sideload or USB OTG, not internal storage`
**根因**：整合包检查执行路径，拒绝从 `/data` 运行。
**解法**：只能 `adb sideload`。

### `adb: sideload connection failed: closed`
**根因**：minadbd 僵死。
**解法**：重启 recovery → 从 recovery UI 主动进入 sideload → `adb devices` 显示 `sideload` 后再推。

---

## 连接与驱动

### `adb: error: failed to copy ... 'Illegal byte sequence'`
**根因**：adb 在 Windows 处理中文/非 UTF-8 文件名。
**解法**：设备端打包再拉：
```bash
adb shell "cd /sdcard && tar -cf /data/local/tmp/s.tar ."
adb pull /data/local/tmp/s.tar .
```

### `remote couldn't create file: No such file or directory`（推 /sdcard 时）
**根因**：屏幕锁定 → FBE 未解密 → `/sdcard` 未挂载。
**解法**：解锁屏幕 + `settings put global stay_on_while_plugged_in 7`。

### `/data/media/0` 下出现 `-UR7cAAAAAB_...` 乱码目录
**根因**：同上（CE 存储未解锁）。
**解法**：解锁后目录名恢复正常。

### `Failed to add driver package: The hash for the file is not present in the specified catalog file`
**根因**：未签名的 inf 被 Windows 拒绝。
**解法**：
```powershell
bcdedit /set testsigning on      # 需要重启
pnputil /add-driver android_winusb_f9u.inf /install
```

---

## Root

### `PARKED: this boot already holds an anchor; reboot before another run`
**根因**：上一轮尝试留下了锚点。
**解法**：重启后重跑，每次尝试之间都要重启（见 `scripts/22-root-retry.ps1`）。

### `[-] __per_cpu_offset read failed` / `[ksu] finit_module=…`
**根因**：内核符号或布局不匹配。
**解法**：检查 `profile.json` 的 release 是否等于 `uname -r`；缺符号补 `ko-syms.txt`。

### `ERR=symbols_missing:1 ksys_unshare`
**根因**：`ko-syms.txt` 缺 `ksys_unshare`。
**解法**：从对应 GKI 的 `System.map` 抄地址补进去。

### `su: inaccessible or not found`
**根因**：su 不在 PATH。
**解法**：用绝对路径 `/data/local/tmp/su -c id`；KSU 是 `/data/adb/ksu/bin/su`。

### 提权过程中设备重启（panic）
**根因**：竞态利用失败。
**解法**：正常损耗，重试；**不要在刷机/恢复进行中尝试 root**。

---

## 数据恢复

### `SQLiteException: not an error (code 0 SQLITE_OK): Could not open the database in read/write mode.`
```
FATAL EXCEPTION: [GT]ColdPool#2
Process: com.tencent.mm
android.database.sqlite.SQLiteException: not an error (code 0 SQLITE_OK):
Could not open the database in read/write mode.
```
**根因**：数据文件的 SELinux **MLS 类别**（`cXXX`）与进程不匹配。典型触发：用了 `restorecon -F`。
**解法**：
```bash
CTX=$(ls -Zd /data/data/com.tencent.mm | awk '{print $1}')
chcon -R "$CTX" /data/data/com.tencent.mm
```
**验证**：`ls -Z` 那个 db 文件，标签要与目录完全一致（含 `c181` 之类）。

### `rm: /data/data/com.tencent.mm: Directory not empty`
**根因**：目录是 app 的挂载点或有打开句柄。
**解法**：`am force-stop <pkg>` 后用 `mv` 挪走，不要 `rm -rf`。

### 恢复后目录多了一层（`/data/data/com.tencent.mm/com.tencent.mm`）
**根因**：`cp -a src dst` 在 dst 存在时的语义。
**解法**：`cp -a /src/. /dst/`（末尾的点必须写）。

### 微信 `EnMicroMsg.db` 从 156 MB 变成 6 MB
**根因**：DB 密钥 = `md5(imei + uin)[:7]`，设备身份变化 → 解密失败 → 重建空库。
**解法**：
1. 原始库副本别覆盖（在 `/data/local/tmp/restore/…`）；
2. 先保证 SELinux 正确再启动；
3. 仍失败则走微信自带迁移 / PC 微信备份；
4. 离线解密参数：`imei`（`system_config_prefs.xml` 里 **hex 编码**）、`uin`（`auth_info_key_prefs.xml` 的 `_auth_uin`）。

### 微信登录页白屏 / 一直转圈
**根因**：走了境外 VPN，微信验证页加载不出来。
**解法**：关代理/VPN，切国内移动数据，重开 App。

---

## 应用安装

### `Failure [INSTALL_FAILED_VERIFICATION_FAILURE: Install not allowed for file:///...]`
**根因**：系统安装校验（或屏幕锁定）。
**解法**：
```bash
settings put global verifier_verify_adb_installs 0
settings put global package_verifier_enable 0
settings put secure install_non_market_apps 1
```

### `Failure [INSTALL_FAILED_DUPLICATE_PACKAGE: Scanning Failed.: Duplicate package ... in pending install requests.]`
**根因**：有卡死的安装会话。
**解法**：`pm install-abandon <sessionId>`（id 来自 `/data/app/vmdl<id>.tmp`）。

### `Failure [INSTALL_FAILED_DUPLICATE_PERMISSION: Package X attempting to redeclare permission Y already owned by Z]`
**根因**：两个包声明同一个 provider 权限（实例：`com.heytap.themestore` vs `com.oplus.themestore` 抢 `com.oplus.themespace.provider.permission.READ_PROVIDER`）。
**解法**：同一台机器只能留一个；`pm uninstall --user 0` 后包定义仍在，权限冲突依旧 → 放弃其中一个。

### `Failure [INSTALL_PARSE_FAILED_NOT_APK: Failed to load asset path .../base.apk]`
**根因**：下载到的不是 APK（常是 HTML 错误页）。实例：curl 抓应用宝直链只拿到 987 字节。
**解法**：检查文件头是否 `PK`；补 `Referer` 头重下。

### 「已屏蔽不安全的应用（针对旧版 Android 开发）」
**根因**：Android 14+ 拒绝低 targetSdk；UI 里没有"仍然安装"。
**解法**：
```bash
adb install --bypass-low-target-sdk-block -r -g app.apk
# APK 只在商店缓存里时：
su -c 'cp /data/app/vmdl<id>.tmp/base.apk /data/local/tmp/_blk.apk'
su -c 'pm install-abandon <id>'
su -c 'pm install --bypass-low-target-sdk-block -r -g /data/local/tmp/_blk.apk'
```

### `mount: /data/local/tmp/cn17/mnt: Invalid argument`（挂 erofs）
**根因**：镜像损坏，或内核不带 erofs。
**解法**：`mount -t erofs -o loop,ro x.img mnt`；确认镜像大小与 payload 一致。

---

## 系统与权限

### `java.lang.SecurityException: ... requires android.permission.MANAGE_USERS`
**根因**：`pm hide` 需要系统权限。
**解法**：改用 root 的 `pm disable` 或 `pm uninstall --user 0`。

### `java.lang.SecurityException: Permission Denial: starting Intent ... requires oplus.permission.OPLUS_COMPONENT_SAFE`
**根因**：OPPO 给系统更新界面加了权限保护，`adb shell` 起不来。
**解法**：只能手动在设置里点；或用 `dumpsys` / 属性判断版本。

### `Error: Failed to set default home.`
**根因**：ColorOS 限制第三方 launcher 成为默认。
**解法**：用 root：`su -c 'cmd package set-home-activity <pkg>/<activity>'`；恢复原生：
```bash
cmd package set-home-activity com.android.launcher/com.android.launcher.Launcher
```

---

## 其它

### `Required key not available`（tar 备份时）
**根因**：CE 存储锁定。
**解法**：解锁屏幕再打包。

### `sysrq_trigwarmd_crash` / 内核 panic（备份中途）
**根因**：kill 掉了 root 的 tar 进程。
**解法**：不要中断；`adb pull` 前先让打包完整结束。
