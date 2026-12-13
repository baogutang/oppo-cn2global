# 07 · 数据恢复（/sdcard + app 私有数据）

> 这是整个流程里**最容易出错、最容易丢数据**的一段。按顺序做，每步都有验证点。

## 0. 铁律

1. **先装 App，再恢复它的数据** —— uid 是按包名安装时分配的，顺序反了数据就白恢复。
2. **恢复 `/sdcard` 前必须解锁屏幕**（FBE）。
3. **不要用 `restorecon -F` 修 app 数据目录的标签** —— 它会抹掉 MLS 类别，导致 app 永久读不到自己的数据（本项目真实踩坑）。

## 1. `/sdcard` 恢复

```powershell
# 1) 确认已解锁、/sdcard 挂载
adb shell "dumpsys window | findstr isKeyguardShowing"   # false
adb shell "ls /sdcard | head"                             # 有真实内容

# 2) 恢复（逐目录 push，避免中文名编码问题）
adb push sdcard\DCIM      /sdcard/
adb push sdcard\Pictures  /sdcard/
...
# 或者设备端解 tar
adb push sdcard.tar /data/local/tmp/
adb shell "cd /sdcard && tar -xf /data/local/tmp/sdcard.tar"

# 3) 刷新媒体库
adb shell "am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard"
# 或直接重启
```

**验证点**：对比 `ls /sdcard/DCIM/Camera | wc -l` 与备份侧文件数。

## 2. app 私有数据恢复（核心流程）

### 2.1 把 tar 推到设备

```powershell
adb push data_data.tar /data/local/tmp/data_data.tar
adb shell "stat -c %s /data/local/tmp/data_data.tar"    # 与本地逐字节对比
```

### 2.2 按包名逐个恢复（推荐）

```bash
#!/system/bin/sh
# restore_one.sh <package>
PKG="$1"
SRC=data/data/$PKG
D=/data/data/$PKG
LOG=/data/local/tmp/restore_$PKG.log
: > $LOG

am force-stop "$PKG"
UID_LINE=$(pm list packages -U | grep -m1 "package:$PKG ")
APPUID=$(echo "$UID_LINE" | sed 's/.*uid://' | tr -d '\r')
[ -z "$APPUID" ] && { echo "not installed: $PKG" >> $LOG; exit 1; }

# 1) 解出该包的数据（tar 里存的是 data/data/<pkg>）
mkdir -p /data/local/tmp/restore
cd /data/local/tmp/restore || exit 1
tar -xf /data/local/tmp/data_data.tar "$SRC" >> $LOG 2>&1

# 2) 挪走新系统的空目录（用 mv，rm -rf 在有挂载时可能报 Directory not empty）
mv "$D" /data/local/tmp/${PKG}_new 2>>$LOG || true
mkdir -p "$D"

# 3) 拷贝内容（注意 $SRC/. 这个点，否则会嵌套一层）
cp -a /data/local/tmp/restore/$SRC/. "$D"/ >> $LOG 2>&1

# 4) uid
chown -R "$APPUID:$APPUID" "$D" >> $LOG 2>&1

# 5) SELinux：拿该 app 目录自己的标签当模板（关键！）
CTX=$(ls -Zd "$D" | awk '{print $1}')
chcon -R "$CTX" "$D" >> $LOG 2>&1
echo "ctx=$CTX uid=$APPUID" >> $LOG
```

**为什么第 5 步这样写**：`ls -Zd /data/data/<pkg>` 给出的就是系统为这个 app 分配的
`u:object_r:app_data_file:s0:c181,c257,c512,c768`，直接把它套到所有文件上，
比任何 `restorecon` 都准确。

**验证点**：

```bash
ls -Z /data/data/<pkg>/<某个数据库文件>
# 必须与目录标签完全一致（含 c181 这类类别）
```

### 2.3 全量恢复（不推荐，仅在没有选择时）

全量 `tar -x` 到 `/data/data` 会把所有包的目录一次性铺回去，但：
- uid 全是旧的；
- 标签全错；
- 对未安装的包还会留下垃圾目录。

如果一定要全量，之后必须：

```bash
# 对每个已安装包重跑 chown + chcon（照 2.2 的第 4、5 步）
```

## 3. 特例：微信

微信的数据布局：

```
/data/data/com.tencent.mm/
├── MicroMsg/
│   ├── <md5(imei+uin)>/     ← 主账号目录，EnMicroMsg.db 在这里
│   ├── 670f6bdf…/           ← 历史/副账号
│   └── …
└── shared_prefs/auth_info_key_prefs.xml   ← _auth_uin / _auth_key
```

三个关键点：

1. **DB 是加密的**，密钥 = `md5(imei + uin)[:7]`。
   `imei` 存在 `shared_prefs/system_config_prefs.xml`，值是 **hex 编码的字符串**：
   ```
   <string name="imei">41383139613261653136343435393830</string>
   → bytes.fromhex(...) = "A819a2ae16445980"
   ```
   uin 存在 `auth_info_key_prefs.xml` 的 `_auth_uin`。
2. **数据库被截断说明密钥不匹配**：启动后 `EnMicroMsg.db` 从 156 MB 变成 6 MB，
   就是微信重建了空库。此时原始库还在 `/data/local/tmp/restore/…` 里，可以重来。
3. **换设备登录会要求验证**：短信 / 好友辅助 / 银行卡。这是安全机制，与数据无关。
   **验证页面加载不出来**时，检查是不是走了境外 VPN —— 关掉 VPN/代理、用国内移动数据。

**崩溃排查**：微信启动即崩 + 日志

```
SQLiteException: Could not open the database in read/write mode
```

→ 就是 SELinux 标签的 MLS 类别不对，按 2.2 第 5 步修。

## 4. 特例：登录态/风控

- 银行、支付类 App 在新设备上会要求重新验证（设备指纹变了），属正常；
- 检测到 root/解锁的 App（部分银行、支付宝）可能限制功能；
  需要时临时 `ksud unload` 卸掉 root 模块，登录后再重新提权。

## 5. 恢复完成检查表

- [ ] `/sdcard` 文件数与备份一致
- [ ] 相册能看到照片、视频能播放
- [ ] 微信能进，聊天列表有历史消息
- [ ] 关键 app（支付/银行/工作）能登录
- [ ] `ls -Z /data/data/<pkg>` 标签全部正确
- [ ] 恢复用的 `/data/local/tmp/*.tar` 已删除（占几十 GB）
