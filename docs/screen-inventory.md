# 屏幕清单（76 屏）

来源：`LingLing-design-preview/scripts/screens-{a..h}.js`；测试列取自 `tests/registry/*.json`。
本文件用于分批实现与进度勾选。

## 使用方式

- 每个批次的 agent 只勾自己批次的行；状态列写 `未开始 / 进行中 / 截图通过 / 存疑`。
- `现有实现` 是功能骨架的参考位置，**以设计稿视觉为准重做**，不要照抄现有布局数值。
- 清单里没有的编号（D7、C0）在设计稿中不存在，不要补造；D7 已拆为 D7a / D7b。
- 新增需求补入的 B5 / B6 / C10 / G6 / G7 / G8 / G9 / G10 目前只存在于低保真线框图与 `tests/registry`，高保真设计稿（`LingLing-design-preview/`）尚未补图，实现时以线框图结构为准。

## 编号口径（已统一）

- 设计稿、低保真线框图、`tests/registry` 现使用同一套屏幕编号：A1–A10、B0–B6、C1–C10、D1 / D1a / D1b、D2–D6、D7a / D7b、D8 / D9、E1–E4、F1–F14、G1–G10、H1–H9。
- H 组统一为 9 屏：H1 设置首页、H2 主题、H3 显示偏好、H4 隐私、H5 封面与天气规则、H6 关于、H7 失败日期、H8 内容密码校验、H9 聊天记录可见性。
- 原设计稿多出的 C9（日卡片·聊天记录不可见）与 G5（回忆·聊天记录不可见）已补入低保真线框图与测试注册表：C9 由 `day_detail_hidden_test.dart`（SYS-H-014）覆盖，G5 由 `content_visibility_scope_test.dart`（SYS-H-015）覆盖。
- 全量屏数 76，与 `tests/validate.py` 的「屏幕覆盖 76 / 76」一致。

## 批次总览

| 批次 | 屏幕范围 | 屏数 |
| --- | --- | --- |
| P1 | A1–A10 启动与同步 | 10 |
| P2 | B0–B6 时间墙与月视图 | 7 |
| P3 | C1–C10 日卡片 | 10 |
| P4 | D1/D1a/D1b 对话流与消息形态 | 3 |
| P5 | D2–D6 评估状态与统计 | 5 |
| P6 | D7a/D7b/D8/D9 异常与不可见态 | 4 |
| P7 | E1–E4 趋势 | 4 |
| P8 | F1–F7 喜好 | 7 |
| P9 | F8–F14 礼物 | 7 |
| P10 | G1–G10 回忆 | 10 |
| P11 | H1–H9 设置 | 9 |

## 明细

| 批次 | sid | 标题 | 分组 | 导航/容器 | 现有实现（参考） | 现有测试 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| P1 | A1 | 启动页 · 配置加载 | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `budget_test.dart`、`cover_sync_test.dart`、`gate_test.dart` 等 4 个 | 未开始 |
| P1 | A2 | 密码门禁 · 输入访问密码 | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `gate_credential_test.dart`、`gate_lock_test.dart`、`gate_lockout_test.dart` 等 5 个 | 未开始 |
| P1 | A3 | 密码门禁 · 连续错误锁定 | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `gate_lockout_test.dart` | 未开始 |
| P1 | A4 | 配置加载超时 CONFIG_TIMEOUT | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `splash_test.dart` | 未开始 |
| P1 | A5 | 待配置 PENDING_CONFIG | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `pending_config_test.dart` | 未开始 |
| P1 | A6 | 鉴权失败 AUTH_FAILED | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `auth_failed_test.dart` | 未开始 |
| P1 | A7 | 同步中 SYNCING | 启动与同步 | 带底部导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `sync_cancel_test.dart`、`sync_memory_test.dart`、`syncing_test.dart` 等 4 个 | 未开始 |
| P1 | A8 | 同步已取消 CANCELLED | 启动与同步 | 带底部导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `sync_cancel_test.dart` | 未开始 |
| P1 | A9 | 同步失败 FAILED | 启动与同步 | 整页无导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `sync_failed_test.dart` | 未开始 |
| P1 | A10 | 部分成功 PARTIAL_SUCCESS | 启动与同步 | 带底部导航 | `lib/gate/password_gate.dart`, `lib/shell/app_shell.dart` | `partial_success_test.dart`、`test_importer.py` | 未开始 |
| P2 | B0 | 时间墙 · 无数据 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `manual_sync_test.dart`、`year_view_test.dart` | 未开始 |
| P2 | B1 | 时间墙 · 年视图 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `timewall_nav_test.dart`、`weather_test.dart`、`year_view_test.dart` | 未开始 |
| P2 | B2 | 年内月份选择页 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `month_picker_test.dart`、`timewall_nav_test.dart`、`weather_test.dart` | 未开始 |
| P2 | B3 | 月视图 · 日卡片墙 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `background_sync_test.dart`、`budget_test.dart`、`card_state_test.dart` 等 12 个 | 未开始 |
| P2 | B4 | 月视图 · 周定位态 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `month_view_test.dart`、`trend_page_test.dart` | 未开始 |
| P2 | B5 | 月视图 · 纪念日标签 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `anniversary_tag_test.dart` | 未开始 |
| P2 | B6 | 月视图 · 正序 / 倒序切换 | 时间墙 | 带底部导航 | `lib/timewall/time_wall.dart`, `lib/timewall/month_view.dart` | `month_sort_test.dart` | 未开始 |
| P3 | C1 | 日卡片 · 封面态（默认态） | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `cover_overlay_test.dart`、`cover_placeholder_test.dart`、`cover_sync_test.dart` 等 7 个 | 未开始 |
| P3 | C2 | 日卡片 · 一句话总结态 | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `day_card_test.dart`、`day_detail_hidden_test.dart`、`summary_edit_test.dart` | 未开始 |
| P3 | C3 | 日卡片 · 评估缺失降级（异常/首次） | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `cover_placeholder_test.dart`、`day_card_test.dart`、`eval_priority_test.dart` 等 7 个 | 未开始 |
| P3 | C4 | 日卡片 · 未同步日 | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `day_card_test.dart`、`weather_test.dart` | 未开始 |
| P3 | C5 | 日卡片长按 · 底部动作面板 | 日卡片 | 带底部导航 · 表单页 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `content_visibility_scope_test.dart`、`day_card_actions_test.dart`、`day_card_test.dart` 等 4 个 | 未开始 |
| P3 | C6 | 编辑一句话总结 | 日卡片 | 带底部导航 · 表单页 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `empty_day_card_test.dart`、`summary_edit_test.dart`、`writeback_conflict_test.dart` 等 4 个 | 未开始 |
| P3 | C7 | 添加 / 编辑备注 | 日卡片 | 带底部导航 · 表单页 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `note_edit_test.dart`、`writeback_test.dart` | 未开始 |
| P3 | C8 | 日卡片 · 当日无消息（弱化样式） | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `day_card_test.dart`、`empty_day_card_test.dart` | 未开始 |
| P3 | C9 | 日卡片 · 聊天记录不可见 | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `day_detail_hidden_test.dart` | 未开始 |
| P3 | C10 | 日卡片 · 当天进行中 | 日卡片 | 带底部导航 | `lib/timewall/day_card.dart`, `lib/edit/day_edit.dart` | `today_card_test.dart` | 未开始 |
| P4 | D1 | 日详情 · 对话流 SUCCESS | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `budget_test.dart`、`day_card_test.dart`、`day_detail_perf_test.dart` 等 14 个 | 未开始 |
| P4 | D1a | 日详情 · 消息形态：引用、图片、语音、视频、表情 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `message_types_test.dart` | 未开始 |
| P4 | D1b | 日详情 · 消息形态：链接、文件、位置、转账、红包、通话、系统 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `message_types_test.dart` | 未开始 |
| P5 | D2 | 日详情 · 互动统计展开 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `balance_test.dart`、`day_detail_test.dart`、`day_stats_test.dart` 等 7 个 | 未开始 |
| P5 | D3 | 日详情 · 评估中 RUNNING | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_detail_test.dart`、`eval_priority_test.dart`、`re_evaluate_test.dart` | 未开始 |
| P5 | D4 | 日详情 · 评估失败 FAILED | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_detail_test.dart`、`test_ai_client.py`、`test_queue.py` | 未开始 |
| P5 | D5 | 日详情 · 待重评 STALE | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_card_test.dart`、`day_detail_test.dart`、`prompt_version_test.dart` 等 4 个 | 未开始 |
| P5 | D6 | 日详情 · 单向对话提示 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `balance_test.dart`、`day_detail_test.dart`、`weather_test.dart` | 未开始 |
| P6 | D7a | 日详情 · 当日无消息 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_detail_test.dart`、`day_stats_test.dart`、`test_queue.py` 等 4 个 | 未开始 |
| P6 | D7b | 日详情 · 该日未同步 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_card_test.dart`、`day_detail_test.dart`、`single_day_sync_test.dart` 等 4 个 | 未开始 |
| P6 | D8 | 日详情 · 当天进行中 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `day_detail_test.dart`、`today_test.dart`、`weather_test.dart` | 未开始 |
| P6 | D9 | 日详情 · 聊天记录不可见 | 日详情 | 带底部导航 | `lib/detail/day_detail_page.dart`, `lib/detail/message_view.dart` | `content_visibility_test.dart`、`day_detail_hidden_test.dart` | 未开始 |
| P7 | E1 | 趋势 · 曲线 Tab | 趋势 | 带底部导航 | `lib/trend/trend_page.dart`, `lib/trend/trend_chart.dart` | `budget_test.dart`、`content_visibility_scope_test.dart`、`display_preference_test.dart` 等 7 个 | 未开始 |
| P7 | E2 | 趋势 · 情绪日历 Tab | 趋势 | 带底部导航 | `lib/trend/trend_page.dart`, `lib/trend/trend_chart.dart` | `emotion_calendar_test.dart`、`emotion_test.dart`、`stats_test.dart` 等 4 个 | 未开始 |
| P7 | E3 | 情绪色系映射速查 | 趋势 | 带底部导航 | `lib/trend/trend_page.dart`, `lib/trend/trend_chart.dart` | `emotion_legend_test.dart`、`emotion_test.dart` | 未开始 |
| P7 | E4 | 趋势 · 无数据 | 趋势 | 带底部导航 | `lib/trend/trend_page.dart`, `lib/trend/trend_chart.dart` | `trend_page_test.dart` | 未开始 |
| P8 | F1 | 喜好 Tab · 列表 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `common_status_test.dart`、`gift_source_test.dart`、`image_display_test.dart` 等 5 个 | 未开始 |
| P8 | F2 | 新增 / 编辑喜好条目 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `image_compress_test.dart`、`image_upload_test.dart`、`preference_form_test.dart` 等 4 个 | 未开始 |
| P8 | F3 | 分类管理 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `category_delete_test.dart`、`category_manage_test.dart` | 未开始 |
| P8 | F4 | 喜好长按面板 + 删除确认 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `add_gift_test.dart`、`preference_delete_test.dart`、`writeback_test.dart` | 未开始 |
| P8 | F5 | 喜好筛选 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `category_delete_test.dart`、`common_status_test.dart`、`filter_state_test.dart` 等 4 个 | 未开始 |
| P8 | F6 | 加入礼物清单 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `add_gift_test.dart` | 未开始 |
| P8 | F7 | 喜好列表 · 空态 / 无匹配 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `preference_list_test.dart` | 未开始 |
| P9 | F8 | 礼物 Tab · 清单 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `add_gift_test.dart`、`gift_dao_test.dart`、`gift_delete_test.dart` 等 5 个 | 未开始 |
| P9 | F9 | 新增 / 编辑礼物条目 | 喜好与礼物 | 带底部导航 · 表单页 | `lib/prefs/preference_page.dart` | `gift_form_test.dart`、`image_compress_test.dart`、`image_upload_test.dart` 等 4 个 | 未开始 |
| P9 | F10 | 礼物状态流转 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `gift_status_test.dart` | 未开始 |
| P9 | F11 | 礼物筛选 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `filter_state_test.dart`、`gift_filter_test.dart` | 未开始 |
| P9 | F12 | 礼物详情 · 来源追溯 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `gift_source_test.dart`、`image_display_test.dart`、`preference_delete_test.dart` | 未开始 |
| P9 | F13 | 礼物归档视图 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `gift_archive_test.dart` | 未开始 |
| P9 | F14 | 礼物清单 · 空态 / 无匹配 | 喜好与礼物 | 带底部导航 | `lib/prefs/preference_page.dart` | `gift_list_test.dart` | 未开始 |
| P10 | G1 | 回忆 · 高光列表 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `content_visibility_scope_test.dart`、`highlight_list_test.dart`、`highlight_manual_test.dart` 等 4 个 | 未开始 |
| P10 | G2 | 删除高光确认 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `highlight_list_test.dart`、`writeback_test.dart` | 未开始 |
| P10 | G3 | 回忆 · 类型筛选态 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `highlight_list_test.dart`、`highlight_test.dart` | 未开始 |
| P10 | G4 | 回忆 · 无高光 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `highlight_list_test.dart` | 未开始 |
| P10 | G5 | 回忆 · 聊天记录不可见 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `content_visibility_scope_test.dart` | 未开始 |
| P10 | G6 | 回忆 · 时间线 Tab | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `memory_timeline_test.dart` | 未开始 |
| P10 | G7 | 回忆 · 时间线空状态 | 回忆 | 带底部导航 | `lib/memory/memory_page.dart` | `memory_timeline_test.dart` | 未开始 |
| P10 | G8 | 新增 / 编辑纪念日 | 回忆 | 带底部导航 · 表单页 | `lib/memory/memory_page.dart` | `anniversary_form_test.dart` | 未开始 |
| P10 | G9 | 选择日期 · 公历 / 农历 | 回忆 | 带底部导航 · 模态弹窗 | `lib/memory/memory_page.dart` | `anniversary_form_test.dart` | 未开始 |
| P10 | G10 | 纪念日管理 | 回忆 | 带返回 · 列表页 | `lib/memory/memory_page.dart` | `anniversary_manage_test.dart` | 未开始 |
| P11 | H1 | 设置首页 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `background_sync_test.dart`、`content_visibility_test.dart`、`failed_dates_test.dart` 等 10 个 | 存疑 |
| P11 | H2 | 主题选择 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `cover_overlay_test.dart`、`theme_golden_test.dart`、`theme_test.dart` 等 4 个 | 存疑 |
| P11 | H3 | 显示偏好 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `card_state_test.dart`、`display_preference_test.dart`、`user_preference_dao_test.dart` 等 4 个 | 存疑 |
| P11 | H4 | 隐私说明 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `privacy_page_test.dart` | 存疑 |
| P11 | H5 | 封面与天气规则说明 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `cover_test.dart`、`rules_page_test.dart` | 存疑 |
| P11 | H6 | 关于 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `about_page_test.dart` | 存疑 |
| P11 | H7 | 失败日期列表 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `failed_dates_test.dart`、`test_queue.py` | 存疑 |
| P11 | H8 | 内容密码校验 | 设置 | 带导航 · 模态校验层 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `content_gate_test.dart`、`content_visibility_service_test.dart` | 存疑 |
| P11 | H9 | 聊天记录可见性 | 设置 | 带底部导航 | `lib/settings/settings_page.dart`, `lib/settings/visibility.dart` | `content_visibility_test.dart` | 存疑 |

## P11 实现与截图记录

H1–H9 已接入 Flutter 应用。设计稿和实现各已留存 108 张截图，覆盖四套主题与手机、平板、桌面三个断点。Flutter 截图使用模拟同步数据。[查看截图](design-spec/shots/)

- H1–H3、H7 使用共用行、日卡片、表单和失败列表。同步摘要、卡片布局、间距和控件样式与设计稿仍有差异。
- H4 使用当前 Web 版实际的后端回写与浏览器存储口径，需随加密缓存和安全存储的接入更新。
- H5 已展示封面和天气的公式、阈值及图标，池内变体和排产矩阵仍待补齐。H6 库结构版本暂无客户端数据源。
- H7 可重试封面下载失败的日期。日文件按需加载，未纳入该失败列表。
- H8、H9 已复用密码表单并接入本机可见性状态，客户端仍需接入服务端下发的密码凭据。
