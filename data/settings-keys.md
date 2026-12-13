# 关键 settings 键速查（本项目实测有效）

## 广告与隐私
| 键 | 命名空间 | 值 | 作用 |
|---|---|---|---|
| limit_ad_tracking | secure/global | 1 | 限制广告跟踪 |
| upload_apk_enable | secure | 0 | 停止上传 APK 样本（OPPO 特有） |
| user_setup_personalization_state | secure | 0 | 关闭初始化个性化 |
| network_recommendations_enabled | global | 0 | Google 网络推荐 |

## 负一屏
| 键 | 命名空间 | 值 |
|---|---|---|
| assistant_screen_type | secure | 0 |
| assistant_screen_type_left_enable | secure | 0 |

## 触感/振动
| 键 | 命名空间 | 值 | 说明 |
|---|---|---|---|
| gesture_side_back_vibrate_enable | secure | 0/1 | 侧滑返回振动（独立开关） |
| haptic_feedback_enabled | system | 0/1 | 系统触感反馈（全局，侧滑实际感受的是这个） |
| keyboard_vibration_enabled | system | 0/1 | 键盘振动 |
| ring_vibration_intensity | system | 0-3 | 来电振动强度（无手势分级） |

## 安装与验证（调试用，别长期关）
| 键 | 命名空间 | 值 | 说明 |
|---|---|---|---|
| verifier_verify_adb_installs | global | 0 | 关 adb 安装校验 |
| package_verifier_enable | global | 0 | 关包校验 |
| install_non_market_apps | secure | 1 | 允许非市场来源 |

## 电源/网络
| 键 | 命名空间 | 值 | 说明 |
|---|---|---|---|
| stay_on_while_plugged_in | global | 7 | 插电常亮（备份/恢复必备） |
| http_proxy | global | host:port / :0 | 全局代理（用完清掉） |

## 区域（跨区后想调整商店目录时用；ro.* 改不了）
| 键 | 命名空间 | 值 |
|---|---|---|
| persist.sys.oplus.region | setprop | CN / OC / EU … |

> `ro.vendor.oplus.regionmark` 是只读，要改必须动 /vendor 分区（不推荐）。
