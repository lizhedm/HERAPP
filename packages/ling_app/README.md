# LingLing 客户端

Web 和 Android 使用同一个 Flutter 应用、`ling_core` 规则和后端 API。Android 使用原生 Flutter 组件，手机布局对照设计稿 390 × 844 逻辑像素版本。边界状态和交互参考需求文档与 Web 页面。

## Android 开发批次

| 批次 | 对照页面 | 验收条件 |
| --- | --- | --- |
| 1. 工程与启动 | A1–A6、B1 | 安装调试 APK，验证待配置、门禁、后端同步、时间墙和系统返回 |
| 2. 时间墙与日详情 | B1–B3、C、D | 走通年月日、卡片切换、长按弹窗、编辑回写和所有消息类型，对照手机稿抽查截图 |
| 3. 趋势、回忆与设置 | E、G、H | 核对图表、筛选、主题和显示偏好，验证数据联动、内容可见性和空态 |
| 4. 喜好礼物 | F | 验证增删改、筛选、归档、分类管理、图片选择和上传 |
| 5. 发布联调 | A7–A10、全量 | 真机验证断网、重连、缓存与回写、密码凭据和版本检查，构建签名安装包 |

## Android 调试

工具链使用 Flutter 3.50、JDK 17、Android SDK 36 和 Android NDK 28.2.13676358。最低支持 Android 7.0（API 24）。

启动本地后端后，从 `packages/ling_app` 运行到 Android 模拟器。

```sh
flutter devices
flutter run -d emulator-5554 \
  --dart-define=LING_API=http://10.0.2.2:8765 \
  --dart-define=LING_TOKEN=dev-local
```

`10.0.2.2` 指向模拟器宿主机。使用 USB 真机联调时，执行 `adb reverse tcp:8765 tcp:8765`，然后将 `LING_API` 改为 `http://127.0.0.1:8765` 并选择对应设备。调试 HTTP 只使用本地联调地址。部署环境通过 HTTPS 后端地址访问，`LING_TOKEN` 需与后端 `LINGLING_TOKEN` 匹配。

`LING_API` 和 `LING_TOKEN` 构建参数仅用于开发联调。未内置配置时，Android 可以在首次启动页配置后端。

生成 ARM64 调试安装包：

```sh
flutter build apk --debug --target-platform android-arm64 \
  --dart-define=LING_API=http://10.0.2.2:8765 \
  --dart-define=LING_TOKEN=dev-local
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n app.lingling.ling_app/.MainActivity
```

## Android 签名安装包

1. 安装 `build/app/outputs/flutter-apk/app-release.apk`。若同一设备已安装调试包，因签名不同无法覆盖安装；卸载调试包会清除本机缓存、配置和待回写数据，请先确认没有未同步的修改。
2. 首次启动点「配置后端」，填入手机能访问的 HTTPS 后端地址和访问令牌。发布包不内置连接信息，也不接受 HTTP。连接信息保存在 Android 本机加密存储中，可在设置页修改。
3. 发布包不使用客户端内置调试密码。后端应先用 `ops/set_password.py` 设置独立的访问门禁和内容门禁密码。版本检查需要后端设置 `LINGLING_APP_VERSION`、`LINGLING_APP_DOWNLOAD_URL`、`LINGLING_APP_SIZE_BYTES` 和 `LINGLING_APP_RELEASE_NOTES`，详见 [后端配置](../../docs/config-reference.md)。

重新打包时，沿用同一发布签名，并递增 `pubspec.yaml` 中的构建号以支持覆盖升级。通过本机的 `android/key.properties` 指定 `storeFile`、`storePassword`、`keyAlias` 和 `keyPassword`；签名密钥和密码文件均不能提交到 Git。不要把访问令牌通过 `--dart-define` 打入发布包，也不要在同一工作区并行运行 Flutter 测试与 APK 构建。

```sh
flutter build apk --release --target-platform android-arm,android-arm64,android-x64
apksigner verify --verbose --print-certs build/app/outputs/flutter-apk/app-release.apk
```

## 回归验证

```sh
flutter test
flutter analyze --no-fatal-infos
flutter test --platform chrome test/detail_message_test.dart \
  --plain-name 'Web 日详情加载 D1a 和 D1b 的消息结构'
```

`android_startup_test.dart` 覆盖待配置、门禁、底栏和系统返回；
`detail_message_test.dart` 覆盖消息解析、原生媒体占位、四主题消息卡片及 500 条消息滚动。
`ling_core` 的规则测试需从 `packages/ling_core` 单独运行 `flutter test`。
测试输出中的跳过用例仍是待实现项，不能算作已通过验收。

本轮 APK、模拟器操作与检查结果见 [Android 验证记录](../../docs/android-validation.md)。
