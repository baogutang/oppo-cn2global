# 13 · 穿戴设备（OPPO Watch）配对与"联名版"问题

> 跨区后很常见的连带问题：手表配不上、配对 App 装不上、想刷"联名定制版"。
> 这篇给结论，省得重复探索。

## 1. 配对 App 有两套，别装错

| 应用 | 包名 | 认哪个账号 | 从哪来 |
|---|---|---|---|
| **OPPO健康**（国行） | `com.heytap.health` | 中国区 OPPO 账号 | 国行固件的 `del-app/Health/Health.apk` |
| OHealth（国际） | `com.heytap.health.international` | 国际区账号 | Google Play / Aptoide |

**症状对照**：

- 装了 OHealth（国际版）+ 中国区账号 → 提示「**不允许跨境登录**」，且地区列表里没有中国；
- 正确组合是 **国行手表 + OPPO健康 + 中国区账号**。

国行版在国际版 ROM 上**没有预装**：

```bash
pm list packages | grep -i health
# 只有 com.oplus.healthservice（系统服务，不是配对 App）
```

→ 必须从国行固件提取（docs/09），提取后：

```bash
su -c 'pm install -r -g --bypass-low-target-sdk-block /data/local/tmp/cn17/Health.apk'
pm list packages | grep heytap.health     # 期望出现 com.heytap.health
```

## 2. 配对流程

```
1. 手机装好 OPPO健康 → 登录中国区账号
2. 手表开机 → 选语言 → 停在「下载 App 并配对」二维码页
3. 手机 OPPO健康 → 设备 → 添加设备 → 扫码
4. 蓝牙配对确认（手机需已开蓝牙：settings get global bluetooth_on = 1）
5. 等同步完成
```

**坑**：扫码后页面白屏/转圈 → 检查是不是走了境外 VPN；关掉代理、切国内移动数据再试。

## 3. "刷成联名版"为什么不成立

以 OPPO Watch X3 理想定制版为例，实测结论：

| 事实 | 依据 |
|---|---|
| 联名版与通用版**同一固件编号**（`OWW261_11_A.xxx`） | 公开固件只有这一个系列 |
| 全网只有通用版包（A.90 / A.105 / A.115 / A.185） | 多个固件源逐一核对 |
| 找不到任何"联名/custom/理想"字样的固件 | 关键词全查无结果 |
| 差异在**服务端下发的授权资源**：专属表盘 + 控车模块 | 联名版功能清单 |

**所以不存在"本地开关"**：即使能拿到手表 root（ColorOS Watch 无公开 root、无 fastboot、无 EDL 自救），
服务器看设备 SN 不匹配照样不下发资源。

**手表刷机的额外风险**：无 fastboot、无线刷社区工具、变砖只能售后。**拿正常手表去赌不划算。**

## 4. 想要联名版的"效果"，能做的部分

```
① 表盘：OPPO健康 → 表盘商店 → 搜联名主题（外观一致）
② 控车：OPPO健康 → 设备 → 卡片 → 添加车辆 → 登录车企账号
③ 开机动画：做不到（固件级资源）
```

## 5. 判断"这块表能不能折腾"的检查表

```bash
# 手表型号/固件版本（在配对 App 的设备信息里看）
# 公开固件是否存在该编号：搜 OWW<xxx>_11_A.<ver>
# 是否有社区刷写工具：搜 <型号> + fastboot / 9008 / 线刷包
```

三条里任何一条为"无"，就不要开始。
