# Android 验证记录

## 日详情对话折叠与备注展示修订包 0.1.8+9

- 当前 APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`a66bc4f87b5e84a2d4bfadebc7ce339c5ad9fc6c214c9b0dd6773580f6195d14`。v2 签名有效，已覆盖安装到 `emulator-5556`。
- 对话流标题可点击折叠或展开消息，备注作为独立只读区展示，折叠消息时仍可见；无消息日也展示已保存备注，聊天内容隐藏时不展示备注。客户端全量测试 150 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 87 条 info。发布构建未执行 Android Lint Vital。

## 日详情长引用完整展示修订包 0.1.8+9

- 当前 APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`e1a681e8595ca6afc0fc92cfa6221a2314e577d113fa03d9158eb8522d3dd754`。v2 签名有效，已覆盖安装到 `emulator-5556`。
- 文本引用保留完整原文，原生气泡按内容自然换行；备用设计界面的引用样式也不再限制两行。图片、语音、视频等媒体引用继续显示类型占位。客户端全量测试 148 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 87 条 info。发布构建未执行 Android Lint Vital。

## 原生日详情与编辑交互修订包 0.1.8+9

- 当前 APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`3063fbdf0e8ea962a70d62a5aa322fc31f7c9452c0c55abe5c27d4104fc2d829`。包内版本 `0.1.8+9`，v2 签名有效，已覆盖安装到 `emulator-5556`。
- 日详情改为原生日期页眉、天气与情绪评估区、折叠互动统计、对话流及只读观察分组；手机操作使用底部面板，宽屏使用锚定菜单。已同步无消息与未同步分别呈现空态并限定各自可用操作，单日同步接入时间墙已有的按日期加载；评估中显示骨架占位，评估失败且无历史分数时显示结果空态，评估中及服务端清单所示当天禁用重新评估。总结与备注编辑页补齐主题化表单、字数计数、AI 原始总结对照和未保存确认。
- 客户端全量测试 147 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 87 条 info。使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 构建。日详情各状态的四主题、多断点逐屏比对及连续帧性能测量尚未完成。

## 原生设置与选择器修订包 0.1.8+9

- 当前 APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`8b25df21beff6d01346d48c23a2937c110939e8d820fb91bc7a465890816dc57`。包内版本仍为 `0.1.8+9`，v2 签名有效，已覆盖安装到 `emulator-5556`；此前版本已完成冷启动抽查。
- 设置 H1 的同步状态、上次同步、已同步与失败天数已按原生双列摘要排布；失败日期入口只在有失败时显示。主题 H2 改为四个带天气图标的预览日格，选中后返回设置首页。原生选择器在滚动表单中改用主题化弹出菜单，礼物来源可关联、解除并再次关联。
- 趋势多指标点选读数改为浮层内横向滚动，`320 × 700` 小屏测试验证读数不溢出且浮层不覆盖绘图区。该尺寸测试还覆盖设置摘要与主题预览；模拟器实图抽查纸月历主题的设置首页和主题选择页，截图保存在本地忽略的 `packages/ling_app/build/android-validation/`。客户端全量测试 134 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 87 条 info。
- 使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 构建；Android Lint Vital 未执行。四主题、多断点全部页面的逐屏比对及连续帧性能测量尚未完成，不能认定所有 UI 已一比一还原或所有设备均无卡顿。

## 原生趋势与喜好礼物视觉修订包 0.1.8+9

- 当时的 APK（现已由上方修订包覆盖）：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`b553c70abda582139685ca9363adf74667d90850f8282d8c9273f3913145c6d5`。包内版本为 `0.1.8+9`，v2 签名有效，曾覆盖安装至 `emulator-5556`。
- Android 发布分支保持原生 Flutter，不加载 WebView。趋势每日数据改为点选图内显示日期与指标读数，不再另列逐日数据。喜好与礼物使用原生列表、筛选、编辑、详情和操作面板；长按操作及礼物状态面板不遮挡主导航。
- 对照 `LingLing-design-preview` 的手机设计稿，调整了筛选分类为默认全部显示、紧凑筛选项、添加喜好页的分类与星级并排布局，并让原生编辑页复用主题壁纸；礼物表单增加解除关联，状态弹层增加彩色标签与当前行高亮。模拟器复查了磨砂主题筛选不透底、全部分类及添加喜好页首屏；趋势图内读数与礼物交互由部件测试覆盖。
- 客户端全量测试 125 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 88 条 info。使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 构建，未执行 Android Lint Vital。
- 目前只对手机磨砂主题的上述关键状态做了实机画面对照。四主题、多断点、全部礼物与操作弹层尚无逐屏像素验收，模拟器也未完成连续帧性能测量，因此不能认定所有 UI 已一比一还原或卡顿已在所有设备上消失。

## 独立趋势指标与门禁轮换发布包 0.1.7+8

- APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`；SHA-256：`02c5171ce57c0d7cf34f7f531e2828f83bba306f88ad7ff2ce9ac3ee77d68000`。Android 版本号 `0.1.7+8`，v2 签名有效，模拟器 `emulator-5556` 覆盖安装成功。
- 趋势将评分与互动统计拆成两组指标栏和两张图，默认分别显示总分、消息总条数；各组可独立多选，周期与粒度共用。日卡片总结内容保留，但不再展示“AI 生成 / 手动编辑”来源标签。
- Android 发布分支全部使用原生 Flutter 页面，主导航保持五个页面及已加载页面状态，不再在切换时销毁页面；状态保留回归测试通过。Android 模拟器实际打开趋势与 TA 视角喜好空态并切换抽查。模拟器录屏只生成单帧，未完成逐帧闪白检测，不能宣称所有设备上绝无空白帧。
- TA 门禁已轮换至 `960928`，`920921` 不变。正式后端重启后，真实会话接口分别返回新码 200、旧码 401、我的密码 200。旧进程内会话已随重启失效。
- 客户端全量测试 117 项通过、74 项跳过；后端 103 项通过；配置清单检查通过。`flutter analyze --no-fatal-infos` 退出码 0，无 error/warning，仍有 90 条 info。
- 使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 构建；Android Lint Vital 未执行。全页面四主题、多断点逐像素视觉验收仍未完成。

## 双视角与互动趋势发布包 0.1.5+6

- APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`，约 56 MB；SHA-256：`8fd3a20ded4193cd536dcb2441cc01f39a80c952a44317956b547a8a06e992da`。Android 版本号 `0.1.5+6`，v2 签名有效。
- 两个门禁视角共用时间墙、趋势和回忆；喜好、礼物与自定义分类按视角隔离。门禁仅冷启动或后台超过 10 分钟后重验，持续在前台使用不因计时锁定。互动统计按视角交换“我的 / TA的”字段；年维度数量按月求和，最长对话条数按月取最大值。
- 趋势支持多选评分及互动统计指标。评分与数量同时选中时分成两张独立纵轴图；在 Android 模拟器实际登录后，查看 2026 年 11 月“总分 + 消息总条数”双图截图，评分曲线未被数量刻度压平。
- 客户端全量测试 114 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，仍有 90 条 info。此前完成的后端测试 102 项、Worker 测试 6 项通过；本次趋势修复未改动后端或 Worker。
- 本包在 `emulator-5556` 覆盖安装成功。`emulator-5554` 原安装包使用不同证书，覆盖安装被 Android 拒绝；未卸载或清除该实例数据。
- 标准 Flutter release 构建仍受 Android Lint 的 `List.removeLast()` 工具链问题阻断，使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 完成签名打包。Lint Vital 未执行。测试生成的 release Java 插件注册文件中，仅移除了不属于发布包的 `integration_test` 注册段。

**视觉验收仍未完成**：本轮只检查纸月历手机上的混合趋势状态。设计清单共 68 个状态屏，现有实现截图涉及 34 个编号，静态设计稿截图涉及 9 个编号，尚无逐屏样式 JSON。时间墙、长按弹窗、趋势其余状态、喜好筛选/新增弹层，以及所有页面的四主题、多断点逐屏逐像素比对和完整交互验收尚未完成，不能认定已与视觉稿一比一一致。

## 视觉修订验证包 0.1.4+5

- APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`，约 56 MB；SHA-256：`f3c8a2f97e987c158cfb6d59f670a5b85a40857a22428c47f564ccb742e59265`。Android 版本号 `0.1.4+5`，v2 签名有效，证书与此前发布包一致。
- Android 发布模式使用与 Web 客户端共享的设计稿 CSS。设计文档和字体编码在进程内缓存，减少切页时的重复加载。纸月历手机断点实图复核了时间墙、日卡片长按选中态、趋势、喜好筛选和新增喜好表单；日详情使用合成日文件确认消息与统计可显示。
- 长按卡片按设计稿描边并抬到遮罩上；趋势移除多余大标题、补齐周期天气与粒度副标题及断点面积层；喜好筛选默认显示 6 个分类并可展开；新增喜好和礼物表单改用紧凑页眉，保留底部导航与图片选择位。
- 客户端全量测试 102 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 无 error/warning，保留 86 条 info。发布模拟器覆盖安装成功，冷启动显示门禁页。
- 标准 `flutter build apk --release` 被 Android Lint 在 Java 17 下调用 `List.removeLast()` 的工具链错误阻断；使用 `./gradlew assembleRelease -x lintVitalAnalyzeRelease` 完成同一 release 变体的签名打包。此次构建未执行 Lint Vital，不能把它记作该项检查通过。

**尚未达到一比一验收**：目前只抽查了纸月历手机重点状态，68 个状态屏的四主题和手机、平板、桌面断点均未完成逐屏逐像素比对；门禁、同步状态、剩余消息形态及图片选择系统流程仍需单独验收。设计预览中带示意数据和技术说明，正式数据与交互需按最新产品要求核对，不能把静态预览截图直接当作全部功能验收。

## 签名发布包 0.1.3+4

- APK：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`，约 59 MB；SHA-256：`71cfcddb88c0bbd16873894976aff0da4627a2920b4de0f1dc03b73952a08c4d`。
- 沿用正式发布证书，`apksigner` v2 校验通过；版本号 `0.1.3+4`。
- 客户端全量测试 93 项通过、74 项跳过；后端全量测试 100 项通过。`flutter analyze --no-fatal-infos` 无 error/warning，保留既有 info 提示。
- 趋势曲线已改为：周固定 7 天、月固定整月每天、年固定 12 个月，缺失评估保留断点。
- 日详情和回忆页现可显示 v3 评估的结构化观察项；后端 36 个历史日期均为 v3/SUCCESS，36 个日期均有 observations。
- 每日 01:00 的 launchd 任务已安装。2026-11-29 00:13 使用 `launchctl kickstart` 实际触发成功（退出码 0）：导出 11 月 28 日的 1 条消息，导入无失败；随后 API 返回该日期 `v3/SUCCESS` 且包含 observations，队列与失败数均为 0。尚未等到自然的 01:00 触发。

## 签名发布包 0.1.2+3

- 当前安装包：`packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`，约 59 MB。使用与 0.1.1 相同的发布证书，APK v2 签名通过。
- SHA-256：`d99f8a9de8eaedefe8f09f968866f09ea3029b38741ca0976c1435fbd05887cb`。
- Android 16 模拟器验证覆盖安装、冷启动和既有配置恢复。在同一日期首次打开详情时后端收到一次日文件请求，再次打开无新增请求，两次均显示相同的 282 条消息。定向测试覆盖缓存优先、远端更新后替换及已知版本一致时不联网。
- 磨砂背景由设计稿 CSS 导出，顶栏、导航和原生弹层使用设计稿的模糊、饱和度与半透明材质。回忆页使用原稿的封面宽度、信息层级、筛选与隐藏态；模拟器验证了磨砂回忆页和长按删除确认，未执行删除。
- 客户端回归 92 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 通过。

本轮完成了重点界面调整和手机模拟器抽查，还未完成四主题全屏逐像素验收或真机平板验收。磨砂壁纸使用设计稿默认配色，未实现随月份情绪分布换色。涉及个人数据的模拟器截图只保留在本机忽略的构建目录中。

## 签名发布包 0.1.1+2

验证日期：2026-11-27。当前安装包为 `packages/ling_app/build/app/outputs/flutter-apk/app-release.apk`（57.6 MB），支持 `arm64-v8a`、`armeabi-v7a` 和 `x86_64`，最低 API 24，目标 API 36。

- APK SHA-256：`9ea6bd4bb1c10f359d5628c3b9539e35e11d780e0746a06d9489b804c8b6a356`。
- `apksigner` 确认 v2 签名有效，与 0.1.0+1 使用同一发布证书。
- 独立 Android 16 ARM64 模拟器连接本机 HTTPS 后端。该实例使用独立 SQLite、合成日文件和仅在测试模拟器信任的临时 CA；应用未关闭或绕过 TLS 校验。
- 使用两个独立凭据验证访问门禁和内容门禁；时间墙同步 1 天，日详情展示 2 条合成消息。
- 飞行模式下保存一条日备注，服务端尚无记录。强制停止并冷启动后，可用缓存进入时间墙，设置仍显示 1 条待回写。恢复网络后自动回写；后端查询返回该备注，待回写归零。
- 旧版检查更新发现 0.1.1+2，下载按钮唤起浏览器。另以 HTTPS 下载并比对 APK 字节，再用 `adb install -r` 覆盖升级。升级后保留后端配置，可读取已回写备注；「关于」显示 0.1.1+2，再查更新显示已是最新版本。
- 客户端回归 88 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 通过。

尚未连接物理 Android 设备或正式 HTTPS 后端；正式域名证书、真机浏览器下载安装及实际账号数据不在本轮验证范围内。安装与配置步骤见 [客户端 README](../packages/ling_app/README.md#android-签名安装包)。

## 历史签名包 0.1.0+1

验证日期：2026-11-27。旧包归档在 `packages/ling_app/build/android-validation/lingling-0.1.0+1.apk`。

- APK SHA-256：`5e29e4d59fc1ce4390bb01f2fe00fe9d448a123334999bb5de318b0567ce0e9d`。
- 专用发布证书 SHA-256：`2eaf8d3add45505512971ff62274b67cb538bbc8f414f4d641263106a0b4a9a5`；`apksigner` 确认 v2 签名有效。
- 在独立 Android 16 ARM64 模拟器全新安装和冷启动。首次启动可直接配置，令牌输入遮蔽，HTTP 被拒绝；使用不可达的 HTTPS 测试端点验证保存、强制停止后恢复、凭据未获取时的重试和重新配置。未访问实际数据。
- 发布包不内置后端地址和令牌；Android 发布门禁不使用本地调试凭据。缺少服务端凭据时保持锁定。
- 客户端回归 86 项通过、74 项跳过；`flutter analyze --no-fatal-infos` 通过，仍有 82 条 info 提示。

本节仅记录旧签名包的验收范围。

## 历史调试包验证

验证日期：2026-11-27。

本轮完成原生日详情消息组件收尾、回归检查，以及首个 ARM64 调试 APK 的构建、安装和模拟器联调。

## 安装包与运行环境

- 安装包：`packages/ling_app/build/app/outputs/flutter-apk/app-debug.apk`，约 89 MiB。
- 应用 ID：`app.lingling.ling_app`；版本：`0.1.0+1`；最低 API 24，目标 API 36。
- SHA-256：`e1f510faa8bcf0e234cb2ea298daa25d89715091310b601a34cec3cb25d5a9b2`。
- 验证设备：Android 16 / API 36 ARM64 模拟器 `lingling_api36`，390 × 844 dp。
- 后端地址：`http://10.0.2.2:8765`。该安装包用于模拟器连接宿主机后端。
- USB 真机需按客户端 README 使用 `127.0.0.1` 重新构建，并执行 `adb reverse tcp:8765 tcp:8765`。

首次构建的下载问题通过本机临时 Maven 代理和分段下载解决，没有修改项目依赖版本或仓库地址。
Flutter ARM64 引擎文件与服务端提供的 MD5 校验值一致；最终 Gradle 构建成功。

## 自动检查

| 检查 | 结果 | 覆盖及限制 |
| --- | --- | --- |
| 客户端 `flutter test` | 71 项通过，74 项跳过 | 跳过项是既有待实现用例，不计入通过项 |
| `ling_core` 测试 | 39 项通过 | 共享规则、聚合与统计 |
| Chrome 日详情消息测试 | 1 项通过 | D1a / D1b 消息结构未回归 |
| `flutter analyze --no-fatal-infos` | 退出码 0 | 无 error / warning，仍有 34 条既有 info 提示 |
| 六项一致性检查 | 全部通过 | 用例清单、生成产物、枚举、规则、配置和手机壳内容；部分未实现目录按脚本规则跳过 |

原生消息检查包含图片与表情尺寸、语音时长、引用、视频、链接、文件、位置、转账、红包、通话、系统消息、OTHER 占位和解析失败降级。
补充四主题手机布局检查，以及 500 条消息滚动到末尾的回归；后者不等同于真机帧耗时基准测试。

## 模拟器实际操作

1. 安装 APK，冷启动成功，显示 LL 门禁；密码输入遮蔽正常。
2. 输入密码后连接本机后端，显示时间墙记录。
3. 年视图 → 月份选择 → 月视图 → 日详情正常，实际日详情加载 498 条消息。
4. 从日详情连续按系统返回，依次回到月视图、月份选择和年视图。
5. 趋势、喜好礼物、回忆和设置四个底栏入口均可打开，设置显示同步完成。
6. 本轮设备运行日志未记录 AndroidRuntime / Flutter error。

截图与构建、测试日志保存在 `packages/ling_app/build/android-validation/`。
实际数据截图留在已忽略的构建目录，不纳入设计稿或源码。

## 尚未验收的范围

本节仅记录当时的调试包；它不代表五个 Android 开发批次全部完成。签名发布包的验收范围以上文为准。
