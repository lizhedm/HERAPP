# Android 发布流程

每次发布从旧版检查更新、下载并覆盖安装，使用同一签名证书和递增的 `pubspec.yaml` 构建号。

1. 完成功能和测试，递增 `packages/ling_app/pubspec.yaml` 的 `version`，例如 `0.1.12+14`。版本名与构建号都应大于上一版。
2. 运行 Flutter 测试和 `flutter build apk --release --target-platform android-arm,android-arm64,android-x64`。使用 `apksigner verify --print-certs` 检查签名，并核对 APK 内的版本号、构建号及旧版证书指纹。
3. 提交并推送源码，创建与版本名一致的草稿 Release，例如标签 `v0.1.12`、标题 `LingLing 0.1.12+14`。正文写本次更新说明，并单列 `APK-Size-Bytes: <字节数>`，供旧客户端的版本接口展示下载进度。
4. 运行 `packages/ling_app/tool/upload_release_parts.sh v0.1.12 <APK路径>`。脚本以 512 KiB 分片上传，可跳过已成功的分片；完成后取得准确字节数和 SHA-256。
   如果本机代理连接 `uploads.github.com` 反复出现 TLS 错误，使用 `env -u HTTPS_PROXY -u HTTP_PROXY -u ALL_PROXY packages/ling_app/tool/upload_release_parts.sh v0.1.12 <APK路径>` 直连重跑；已上传的分片会跳过。
5. 手动触发 GitHub Actions 的「合并并发布 Android APK」，输入 `tag`、`version`、`expected_size` 和 `expected_sha256`。工作流在云端合并并校验，上传完整 APK，核对远端资产，清理分片，最后发布草稿。
6. 发布后核对 GitHub 最新正式 Release 只有完整 `app-release.apk`，资产状态为 `uploaded`，大小与 SHA-256 一致。随后调用生产后端 `/v1/app-version`，确认版本、下载地址和大小与该 Release 一致，并检查下载地址可访问。
7. 在已安装上一版的 Android 设备上执行「检查更新 → 下载新版本 → 安装」，确认安装后版本号及原有数据。该步骤是每次发布的验收门禁。

后端设置一次 `LINGLING_APP_RELEASE_REPO=lizhedm/HERAPP` 后，版本接口自动读取 GitHub 最新正式 Release；静态 `LINGLING_APP_*` 保留为网络故障时的兜底。GitHub 的公开 Atom 订阅和 APK 下载跳转无需私有令牌。接口缓存成功结果 5 分钟，刚发布时可稍后重试；不能把仅有草稿或不完整 APK 的版本当成已发布版本。
