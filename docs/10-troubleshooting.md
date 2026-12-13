# 10 · 坑位总表（Troubleshooting）

> 格式：**症状 → 根因 → 命令/解法 → 验证**。
> 新增条目请照此格式追加，并在 PR 描述里附上日志片段。

---

## A. 连接与设备识别

### A1 `adb: error: ... 'Illegal byte sequence'`
- **根因**：adb 在 Windows 上处理非 UTF-8/中文文件名时出错。
- **解法**：改成设备端打包再拉，或逐目录 push/pull：
  ```bash
  adb shell "cd /sdcard && tar -cf /data/local/tmp/sdcard.tar ."
  adb pull /data/local/tmp/sdcard.tar .
  ```
- **验证**：本地 tar 里的条目数与 `ls -R /sdcard | wc -l` 同量级。

### A2 `fastboot devices` 认不到设备，但设备管理器里有黄色感叹号
- **根因**：fastbootd（userspace）用的是 `VID_18D1&PID_D00D`，需要单独驱动。
- **解法**：`pnputil /add-driver <inf> /install`；被哈希校验拦就先 `bcdedit /set testsigning on` 重启。
- **验证**：`fastboot devices` 在 bootloader 与 fastbootd 两种模式下都列出设备。

### A3 `adb reboot bootloader` 后 `fastboot devices` 空，几秒后回到系统
- **根因**：该固件 ABL 的 fastboot 窗口极短。
- **解法**：用后台常驻的 `fastboot flash`（会等设备出现）；有 root 时写 `misc=boot-fastboot`：
  ```bash
  su -c 'dd if=/dev/zero of=/dev/block/by-name/misc bs=1024 count=2'
  su -c 'printf boot-fastboot | dd of=/dev/block/by-name/misc bs=1 conv=notrunc'
  ```
- **注意**：misc 里如果残留旧命令（如 "bootloader"），会拼成 `boot-fastbootloader` 这种非法串 → 先清零。

---

## B. 解锁与刷机

### B1 `fastboot flashing unlock` → `Unrecognized command`
- **根因**：GBL payload 与固件版本不匹配，ABL 没进解锁模式。
- **解法**：换与当前 `oplusrom` / 内核严格匹配的 payload，重新写 `abl` + `efisp`，`reboot-bootloader` 后再试。

### B2 `Not enough space to resize partition`
- **根因**：把逻辑分区往两个槽位都刷了，super 容量不够。
- **解法**：只刷当前槽（`fastboot getvar current-slot`）；已污染的槽先删：
  ```bash
  fastboot delete-logical-partition my_stock_b
  fastboot delete-logical-partition product_b
  fastboot delete-logical-partition system_b
  ```

### B3 `adb: sideload connection failed: closed`
- **根因**：minadbd 处于僵死状态。
- **解法**：重启 recovery，**从 recovery UI 里主动进 sideload**，`adb devices` 显示 `sideload` 后再推包。

### B4 `ERROR: Use ADB sideload or USB OTG, not internal storage`
- **根因**：整合包检测到执行路径在 `/data`。
- **解法**：只能走 `adb sideload`。

### B5 刷完开机循环：黄警告 → 重启 → recovery
- **根因**：`/data` 没有按新固件要求重建（FBE 结构不对）。
- **解法**：进 **stock recovery** 执行格式化 data，再重启。
  注意：fastboot 的 `-w` 只擦除，不解 FBE 结构。

### B6 `rm -rf /data/data/<pkg>` → `Directory not empty`
- **根因**：该目录是 app 的挂载点/有打开的文件句柄。
- **解法**：先 `am force-stop`，然后 `mv` 走而不是 `rm`：
  ```bash
  am force-stop <pkg>; mv /data/data/<pkg> /data/local/tmp/<pkg>_old
  ```

### B7 `cp -a /src /dst` 之后数据"多了一层"
- **根因**：目标已存在时 `cp -a src dst` 会把 src 拷成 `dst/src`。
- **解法**：用 `cp -a /src/. /dst/`（末尾的点非常重要）。
- **验证**：`ls /data/data/<pkg>` 里应直接是 `MicroMsg` 等子目录，不是 `<pkg>`。

---

## C. Root

### C1 `PARKED: this boot already holds an anchor; reboot before another run`
- **根因**：上一轮尝试留下了锚点。
- **解法**：重启后重跑。重试脚本见 `scripts/22-root-retry.ps1`（重启 → 等 `sys.boot_completed=1` → 跑 exp → 查 `su`）。

### C2 `ERR=symbols_missing:1 ksys_unshare`
- **根因**：`ko-syms.txt` 缺符号。
- **解法**：从对应 GKI 的 `System.map` 补上 `ksys_unshare` 的地址。

### C3 提权后进程 panic 重启
- **根因**：竞态利用失败。
- **解法**：属正常损耗，重试即可；**不要在刷机/恢复过程中尝试 root**。

### C4 `su: inaccessible or not found`
- **根因**：su 没装进 PATH；KSU 的 su 在 `/data/adb/ksu/bin/` 或 `/system/bin/`。
- **解法**：用绝对路径（如 `/data/local/tmp/su -c id`），或 `ksud install` 装 userspace。

---

## D. 数据恢复

### D1 恢复 `/sdcard` 报 `remote couldn't create file: No such file or directory`
- **根因**：锁屏中，FBE 未解密，`/sdcard` 未挂载。
- **解法**：解锁屏幕 + `settings put global stay_on_while_plugged_in 7`。

### D2 `/data/media/0` 下出现 `-UR7cAAAAAB_...` 乱码目录
- **根因**：同上，CE 存储未解锁。
- **解法**：解锁后目录名恢复正常。

### D3 App 启动即崩：`SQLiteException: Could not open the database in read/write mode`
- **根因**：数据文件的 SELinux MLS 类别与进程不匹配（常见于用 `restorecon -F` 之后）。
- **解法**：
  ```bash
  CTX=$(ls -Zd /data/data/<pkg> | awk '{print $1}')
  chcon -R "$CTX" /data/data/<pkg>
  ```
- **验证**：`ls -Z /data/data/<pkg>/*.db` 与目录标签完全一致（含 `c181` 之类类别）。

### D4 用 `restorecon -F` 后数据彻底读不出来
- **根因**：`-F` 强制重算标签，把 per-app 的 MLS 类别抹成 `s0`。
- **解法**：只能重新从备份恢复，并按 D3 的方式修标签。**记住：不要对 app 数据用 `restorecon -F`。**

### D5 微信聊天记录没了 / 数据库从 156 MB 变 6 MB
- **根因**：DB 密钥 = `md5(imei + uin)[:7]`，设备身份变了 → 解密失败 → 微信重建空库。
- **解法**：
  1. 保留原始库副本（`/data/local/tmp/restore/...`），不要覆盖；
  2. 先修好 SELinux（D3），再启动；
  3. 若仍重建，走 App 自带迁移 / PC 微信备份；
  4. 离线解密需要 `imei`（hex 编码在 `system_config_prefs.xml`）与 `uin`（`auth_info_key_prefs.xml`）。

### D6 微信登录页面白屏
- **根因**：走了境外 VPN，微信的安全验证页加载不出来。
- **解法**：关 Wi-Fi 代理/VPN，切国内移动数据，重开微信。

### D7 银行/支付类 App 不让登录
- **根因**：设备指纹变化 + root/解锁检测。
- **解法**：先按提示走验证；若被 root 检测拦，临时卸掉 root 模块再登录：
  ```bash
  su -c 'ksud unload'
  ```

---

## E. 应用安装

### E1 「已屏蔽不安全的应用（针对旧版 Android 开发）」
- **根因**：Android 14+ 拒绝低 `targetSdk`。
- **解法**：`adb install --bypass-low-target-sdk-block`；APK 在商店缓存里时从 `/data/app/vmdl*.tmp/base.apk` 抓。

### E2 `INSTALL_FAILED_VERIFICATION_FAILURE: Install not allowed`
- **根因**：系统安装校验。
- **解法**：`settings put global verifier_verify_adb_installs 0` + `package_verifier_enable 0`。

### E3 `INSTALL_FAILED_DUPLICATE_PACKAGE ... in pending install requests`
- **根因**：有卡死的安装会话。
- **解法**：`pm install-abandon <sessionId>`（id 就是 `vmdl<id>.tmp` 里的数字）。

### E4 `INSTALL_FAILED_DUPLICATE_PERMISSION`
- **根因**：两个包声明同一个 permission（典型：国际版主题商店 vs 国行主题空间）。
- **解法**：只能保留一个；先卸旧再装新（`pm uninstall --user 0` 后仍可能残留包定义 → 权限冲突依旧，此时放弃其中一个）。

---

## F. 系统与外观

### F1 开机黄色「设备已解锁，无法验证」
- **根因**：`ro.boot.verifiedbootstate=orange`。
- **解法**：只有回锁能消除（且要求所有分区官方签名）。否则无法关闭。
- **不要**为了消警告去回锁一台改过分区的机器。

### F2 第三方桌面把图标/布局全打乱
- **根因**：换 launcher 不会保留原桌面布局。
- **解法**：`cmd package set-home-activity com.android.launcher/com.android.launcher.Launcher` 恢复，再 `pm uninstall` 卸掉第三方桌面。
- **教训**：只想要"改图标风格"时，用图标包，不要换 launcher。

### F3 状态栏/通知栏改 iOS 风格
- **根因**：需要改 SystemUI APK（签名/odex 校验）。
- **结论**：ColorOS 上做不到，硬改必开机失败。

---

## G. 存储与清理

### G1 `/data` 被备份文件占满
```bash
adb shell "rm -f /data/local/tmp/*.tar /data/local/tmp/cn17/*.img"
adb shell "df -h /data"
```

### G2 卸载挂载点失败
```bash
su -c 'umount -l /data/local/tmp/cn17/mnt'    # 懒卸载
```
