# 国行可卸载应用清单（来自 ColorOS PMA110_17.0.2.300(CN01) 的 my_stock.img / del-app）

| del-app 目录 | 真实包名 | 建议 |
|---|---|---|
| Health | `com.heytap.health` | **装**（OPPO Watch 配对必需） |
| Shortcuts | `com.coloros.shortcuts` | **装**（快捷指令，很实用） |
| FamilyGuard | `com.coloros.familyguard` | 按需（家人守护） |
| OplusEmail | `com.android.email` | 按需（邮件） |
| OplusDocumentsReader | `andes.oplus.documentsreader` | 按需（文档阅读） |
| OppoTranslation | `com.coloros.translate` | 按需（翻译） |
| OPBreathMode | `com.oneplus.brickmode` | 按需（呼吸训练） |
| Calculator2 | `com.coloros.calculator` | 国际版通常已有 |
| Calendar | `com.oplus.calendar` | 国际版通常已有 |
| Clock | `com.coloros.alarmclock` | 国际版通常已有 |
| FileManager | `com.coloros.filemanager` | 国际版通常已有 |
| OppoNote2 | `com.coloros.note` | 国际版通常已有 |
| OppoWeather2 | `com.coloros.weather2` | 国际版通常已有 |
| OppoCompass2 | `com.coloros.compass2` | 国际版通常已有 |
| OcrScanner | `com.coloros.ocrscanner` | 国际版通常已有 |
| NewSoundRecorder | `com.coloros.soundrecorder` | 国际版通常已有 |
| BackupAndRestore | `com.coloros.backuprestore` | 国际版通常已有 |
| Music | `com.heytap.music` | 可删（广告多） |
| BrowserVideo | — | 可删 |
| Gamecenter | — | 可删 |
| OPPOStore | `com.heytap.market` | 可删（需要国内目录时再装） |
| PhoneManagerLite | — | 可删 |
| KeKeThemeSpace | `com.heytap.themestore` | ⚠️ 与 `com.oplus.themestore` 权限冲突，二选一 |
| KeKeUserCenterMember | — | 可删 |
| KeKePay | — | 可删（需要国内支付环境） |
| FinShellWallet | `com.finshell.wallet` | 需要国内金融/公交服务 |
| TickService | — | 可删 |
| SoftsimRedteaRoaming | — | 海外流量，可删 |
| RiderMode | — | 送外卖用 |
| UPTsmService | — | TSM 服务，按需 |
| Tips | `com.oplus.tips` | 可删 |
| Melody | `com.oplus.melody` | 按需 |
| AIPaper | — | AI 壁纸，可删 |

## 提取命令速查

```bash
# 列出全部
adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh list'"

# 提取单个
adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh extract Health'"

# 清理
adb shell "su -c 'sh /data/local/tmp/60-extract-cn-apps.sh cleanup'"
```
