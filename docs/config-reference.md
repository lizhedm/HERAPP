# LingLing 配置项清单

技术方案 6.4 要求全部可配置项集中在 `AppConfig`（只读）与 `UserPreference`（用户可写）两个结构，
服务内部不出现硬编码阈值。本文件是配置项的单一出处，含键名、类型、默认值、取值范围、生效时机。

`tests/check_config.py` 在 CI 中校验本文件与代码结构的键名集合一致。
新增配置项时同时更新结构定义、默认值、本文件、以及一个断言默认值的测试，缺一项则构建失败。

生效时机的三种取值含义固定：

- **启动** 启动时读取一次，修改后需重启应用
- **即时** 写入后当前界面立即生效
- **下次同步** 写入后在下一次同步或下一次评估调度时生效

---

## AppConfig 只读配置

来源为配置文件，`ConfigService` 只读取不写入。需求 3.7 列出该结构的四个分组。

### sync 同步

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `sync.baseUrl` | string | 无，必填 | 合法 http/https URL | 启动 | 3.7 |
| `sync.authHeader` | string | `Authorization` | 非空字符串 | 启动 | 3.7 |
| `sync.token` | string | 无，必填 | 非空字符串，存入系统安全存储 | 启动 | 3.7、11 |
| `sync.manifestPath` | string | `/v1/manifest` | 以 `/` 开头的路径 | 启动 | 3.7 |
| `sync.dayFilePathTemplate` | string | `/v1/days/{date}` | 含 `{date}` 占位符的路径 | 启动 | 3.7 |
| `sync.timeoutSeconds` | int | 30 | 5-120 | 下次同步 | 3.7 |
| `sync.retryCount` | int | 3 | 0-10 | 下次同步 | 3.7、3.6 |
| `sync.batchSize` | int | 30 | 1-100 | 下次同步 | 3.7 |
| `sync.autoSyncOnLaunch` | bool | true | — | 启动 | 3.7 |
| `sync.scheduledIntervalMinutes` | int | 0 | 0 表示关闭，否则 15-1440 | 启动 | 3.7 |

### ai AI 服务

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `ai.baseUrl` | string | `https://api.deepseek.com` | 合法 http/https URL | 启动 | 3.7 |
| `ai.model` | string | `deepseek-flash` | 非空字符串，后端启动时校验可用 | 启动 | 3.7、技术方案 3.4 |
| `ai.promptVersion` | string | `v2` | 与后端 `prompts/` 下的版本文件对应 | 启动 | 3.7、6.2 |
| `ai.apiKey` | string | 无，启用评估时必填 | 由后端进程环境变量读取 | 启动 | 3.7、11 |
| `ai.concurrency` | int | 3 | 1-5 | 启动 | 3.7、6.3 |
| `ai.maxDatesPerSync` | int | 300 | 1-1000 | 启动 | 3.7、6.3 |
| `ai.retryCount` | int | 2 | 0-5 | 启动 | 3.4、6.3 |

### importer 导入与定时任务

作用域为后端。`importer.timezone` 随 manifest 下发给客户端用于本地换算，其余两项只在后端生效，客户端配置文件中不存在。
定时任务由 launchd 每次执行时启动独立进程，因此三项的生效时机均为启动：改动后下一次执行即生效，不需要重启常驻服务。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `importer.timezone` | string | `Asia/Shanghai` | IANA 时区名 | 启动 | 6.1、3.13 |
| `importer.exportDir` | string | `~/LingLing/export` | 后端本机的绝对路径或 `~` 展开路径 | 启动 | 3.13 |
| `importer.compensationDays` | int | 7 | 1-30 | 启动 | 3.13 |

`importer.compensationDays` 为定时任务回看的天数。调大使更久以前的失败日期仍能自动补齐，代价是每次执行的扫描范围变大；调小使扫描更快而故障修复窗口变窄。

### thresholds 阈值

全部取自需求的判定条件，调整后 `ruleVersion` 递增并清空派生缓存重算。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `thresholds.configLoadTimeoutSeconds` | int | 8 | 3-30 | 启动 | 3.1 |
| `thresholds.fogBalanceBelow` | int | 40 | 0-100 | 即时 | 7.2 |
| `thresholds.balanceMinMessages` | int | 4 | 1-50 | 即时 | 6.4 |
| `thresholds.snowMessageCountBelow` | int | 10 | 0-100 | 即时 | 7.2 |
| `thresholds.snowEmotionAtLeast` | int | 50 | 0-100 | 即时 | 7.2 |
| `thresholds.highlightOverallAtLeast` | int | 85 | 0-100 | 即时 | 8.1 |
| `thresholds.highlightEmotionAtLeast` | int | 70 | 0-100 | 即时 | 8.1 |
| `thresholds.highlightOverallAlone` | int | 90 | 0-100 | 即时 | 8.1 |
| `thresholds.funMomentCountAtLeast` | int | 2 | 1-3 | 即时 | 8.1 |
| `thresholds.summaryMaxChars` | int | 120 | 10-200 | 即时 | 4.8、6.2 |
| `thresholds.noteMaxChars` | int | 200 | 10-500 | 即时 | 4.9 |
| `thresholds.highlightCandidateMax` | int | 3 | 1-10 | 下次同步 | 6.2 |
| `thresholds.gateGraceMinutes` | int | 10 | 1-120 | 即时 | 3.10 |
| `thresholds.gateMaxAttempts` | int | 5 | 3-10 | 即时 | 3.10 |
| `thresholds.gateLockoutSeconds` | int | 60 | 30-600 | 即时 | 3.10 |

### image 图片处理

压缩与缓存的全部数值取自需求 3.12。质量阶梯以逗号分隔的降序整数表达，`ImageService` 按序重压直至体积达标。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `image.maxEdgePixels` | int | 1600 | 512-4096 | 即时 | 3.12 |
| `image.qualitySteps` | string | `80,70,60` | 1-3 个 1-100 的降序整数 | 即时 | 3.12 |
| `image.maxBytes` | int | 2097152 | 262144-10485760 | 即时 | 3.12 |
| `image.compressTimeoutSeconds` | int | 3 | 1-30 | 即时 | 3.12 |
| `image.thumbEdgePixels` | int | 320 | 96-1024 | 启动 | 3.12 |
| `image.cacheMaxBytes` | int | 209715200 | 52428800-2147483648 | 即时 | 3.12 |
| `image.unreferencedRetentionDays` | int | 7 | 1-90 | 下次同步 | 3.12 |

封面图由后端分配与下发（需求 5.2），客户端不内置封面资源，因此客户端没有封面相关的配置项。封面缓存按内容哈希持久保存，不受 `image.cacheMaxBytes` 约束。

### gate 访问密码

`gate.password` 作用域为后端：由 `ops/set_password.py` 写入后端库，客户端配置文件中不存在该键。其余三项作用域为客户端。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `gate.password` | string | `920921` | 我的 6 位门禁；由 `ops/set_password.py --scope gate` 写入哈希 | 下次同步 | 3.10 |
| `gate.taPassword` | string | `960928` | TA 的 6 位门禁；由 `ops/set_password.py --scope gate_ta` 写入哈希 | 下次同步 | 3.10 |
| `gate.hashAlgo` | string | `argon2id` | 固定值 | 启动 | 3.10 |
| `gate.defaultPasswordHash` | string | 无，必填 | argon2id 哈希串 | 启动 | 3.10 |
| `gate.defaultSalt` | string | 无，必填 | base64 编码的 16 字节盐值 | 启动 | 3.10 |

门禁通过后，前台持续使用不超时；仅进入后台满 10 分钟、冷启动或手动锁定时重新验证。喜好、礼物及自定义分类按门禁视角分开保存；时间墙、趋势和回忆仍读取共享记录。历史喜好与礼物归入“我”的视角。

### contentGate 内容密码

控制聊天记录可见性开关的密码。与 `gate` 分组同构而取值独立：默认值相同，哈希与盐值各自生成，因此两道密码相互不泄露。
`contentGate.password` 作用域为后端，由 `ops/set_password.py --scope content` 写入后端库；其余两项作用域为客户端。
错误次数上限与锁定时长沿用 `thresholds.gateMaxAttempts` 与 `thresholds.gateLockoutSeconds`，锁定计数与门禁各自独立，因此不另设键名。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `contentGate.password` | string | `QWEasdZXC@2026` | 长度不少于 8 位且含字母与数字 | 下次同步 | 12.4 |
| `contentGate.defaultPasswordHash` | string | 无，必填 | argon2id 哈希串 | 启动 | 12.4 |
| `contentGate.defaultSalt` | string | 无，必填 | base64 编码的 16 字节盐值 | 启动 | 12.4 |

内容密码没有免输入有效期：每次切换可见性都要求输入，因此 `thresholds.gateGraceMinutes` 只作用于门禁。

---

## UserPreference 用户可写偏好

保存在本地缓存库，由设置页写入，随回写队列提交后端，因此主题与显示偏好在各端一致。

| 键名 | 类型 | 默认值 | 取值范围 | 生效时机 | 需求 |
| --- | --- | --- | --- | --- | --- |
| `theme` | Theme | `PAPER_CALENDAR` | 需求 14.26 的 4 个取值 | 即时 | 12.2、13 |
| `cardDefaultState` | CardState | `COVER` | 需求 14.1 的 2 个取值 | 下次进入月视图 | 12.4、13 |
| `trendMetric` | TrendMetric | `OVERALL_SCORE` | 需求 14.24 的 3 个取值 | 下次进入趋势页 | 12.4、13 |
| `trendGranularity` | TrendGranularity | `MONTH` | 需求 14.25 的 3 个取值 | 下次进入趋势页 | 12.4、13 |
| `curveOverlay` | bool | false | — | 下次进入趋势页 | 12.4、13 |
| `statsExpanded` | bool | false | — | 下次进入日详情 | 12.4、13 |
| `updatedAt` | datetime | 写入时间 | — | 即时 | 13 |

`cardDefaultState` 作用于进入月视图时的卡片初始化。单张卡片切换后的当前状态为视图层临时状态，
随月视图生命周期存在，不写回本结构也不参与回写。

聊天记录可见性开关不在本结构内。需求 12.4 规定该开关仅本机生效，而本结构的全部键名随回写队列提交后端并在各端一致，
两者语义相反。该开关存于本机的 `content_visibility` 表，由 `ContentVisibilityService` 读写。

---

## 密钥处理

客户端的 `sync.token` 存入系统安全存储，供客户端访问 LingLing 后端。
DeepSeek API Key 通过 `LINGLING_AI_API_KEY` 注入 Mac 上的后端进程。
需求 11 与技术方案 9.2 规定其轮换方式。

`gate.password` 与 `contentGate.password` 的明文只存在于执行 `ops/set_password.py` 时的命令行入参，
脚本按 `--scope` 写入后端库的是 argon2id 哈希与盐值。`/v1/gate` 与 `/v1/content-gate` 只下发哈希与盐值，
客户端取到后存入系统安全存储。明文不落盘、不进日志、不出现在任何接口响应中。

两个 scope 各自生成随机盐，因此两处设为相同明文时库中的哈希不相同，从库文件无法判断两道密码是否一致。

v3 评估除分数、总结、亮点和有趣片段外，还返回最多两条的 `observations.supportSignals`、
`observations.topics` 和 `observations.risks`，用于记录支持信号、当天主题与需要留意的风险；
没有证据时返回空数组，不为凑数生成内容。每日 00:05 任务先导出前一天，再导入并由常驻评估执行器处理队列。
macOS 上的 launchd 任务使用 `backend/.venv/bin/python`。若定时日志 `backend/logs/daily-sync.log` 提示
`Operation not permitted`，需在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中加入日志指出的
Python.app（当前为 Homebrew Python 3.12 的 `Resources/Python.app`），退出并重新打开该程序后执行
`launchctl kickstart gui/$(id -u)/com.lingling.daily-import` 验证；错误详情见 `backend/logs/daily-sync.err`。

## 后端运行配置

后端在启动时通过 `backend/app/config.py` 读取进程环境变量。调整配置后重启常驻 Uvicorn 服务。

| 环境变量 | 用途 | 默认值 |
| --- | --- | --- |
| `LINGLING_TOKEN` | 客户端访问 LingLing 时发送的 Bearer Token。轮换期间可用逗号分隔多个令牌 | 空 |
| `LINGLING_AI_API_KEY` | 在 DeepSeek 平台创建的 API Key，由后端发送给 DeepSeek | 空 |
| `LINGLING_AI_BASE_URL` | DeepSeek API 根地址。后端拼接 `/models` 和 `/chat/completions` | `https://api.deepseek.com` |
| `LINGLING_AI_MODEL` | DeepSeek 模型 ID | `deepseek-flash` |
| `LINGLING_PROMPT_VERSION` | `backend/prompts/` 下的模板版本 | `v3` |
| `LINGLING_AI_CONCURRENCY` | 后端同时执行的评估任务数 | 3 |
| `LINGLING_AI_RETRY_COUNT` | 每次生成请求遇到限流、临时服务错误或网络错误时的重试次数 | 2 |
| `LINGLING_AI_MAX_DATES_PER_SYNC` | 每批评估日期上限 | 300 |
| `LINGLING_APP_VERSION` | `GET /v1/app-version` 下发的版本号，例如 `1.1.0+12` | 空 |
| `LINGLING_APP_DOWNLOAD_URL` | `GET /v1/app-version` 下发的安装包下载地址 | 空 |
| `LINGLING_APP_SIZE_BYTES` | 安装包字节数，用于下载前展示大小和无 Content-Length 时的进度计算 | 0 |
| `LINGLING_APP_RELEASE_NOTES` | 更新说明纯文本；可用换行分隔条目 | 空 |
| `LINGLING_APP_RELEASE_REPO` | 从该 GitHub 仓库的最新正式 Release 自动读取 Android 版本，例如 `lizhedm/HERAPP` | 空 |

在 [DeepSeek 平台](https://platform.deepseek.com/api_keys) 创建 Key。在 macOS 的 zsh 中，进入仓库根目录后启动服务。两个凭据通过终端隐藏输入。

```zsh
cd backend
read -rs 'LINGLING_AI_API_KEY?DeepSeek API Key: '
print
read -rs 'LINGLING_TOKEN?LingLing 后端访问令牌: '
print
export LINGLING_AI_API_KEY LINGLING_TOKEN
uv run --locked uvicorn app.main:app --host 127.0.0.1 --port 8765
```

使用服务管理器部署时，把环境变量注入常驻 Uvicorn 服务的启动环境。定时导入进程负责导入与入队，DeepSeek 调用由常驻服务执行。
发布 Android APK 时，设置一次 `LINGLING_APP_RELEASE_REPO=lizhedm/HERAPP` 并重启后端。版本接口会校验 GitHub 最新正式 Release 的标签、完整版本号和 APK 下载跳转，成功后缓存 5 分钟；GitHub 暂不可用时回退到已配置的 `LINGLING_APP_VERSION`、`LINGLING_APP_DOWNLOAD_URL` 等静态信息。首次启用时仍应填写静态兜底值。每次发布后必须核对 `/v1/app-version` 已返回新版本和可下载的 APK，流程见 [Android 发布流程](android-release.md)。

向 `GET /v1/health` 发送 `Authorization: Bearer <LINGLING_TOKEN>`，查看 `detail.evaluator`。
`READY` 表示已通过模型探测，`NOT_CONFIGURED` 表示缺少 Key，`MODEL_UNAVAILABLE` 表示模型列表请求失败或未返回所配置的模型。
评估任务通过 `POST /v1/evaluations/enqueue` 入队，可用 `GET /v1/evaluations/progress` 和 `GET /v1/evaluations` 查看进度和结果。
