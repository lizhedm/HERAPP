# 后端接口开发 · Agent 分批开发提示词

本文件是给 AI Agent 直接执行的后端开发说明。Agent 只需读本文件，按「公用前缀 + 对应批次任务卡」执行。
一次只做一个批次；做完通过验收再进入下一批。

> 截至 2026-11-26，B1–B6、应用版本查询与评估取消均已落地。本文件兼作回归与再开发说明。

- 仓库根目录：`/Users/zhe/Documents/TophantAIGit/HERAPP`
- 后端目录：`backend`（FastAPI + SQLite，Python ≥3.12，uv 管理依赖）
- 技术方案：`技术方案V1.0.md` 第 3 章（3.1–3.13）
- 配置清单：`docs/config-reference.md`（ai / importer / image / gate / contentGate / thresholds 分组）
- 用例规格：`backend/tests/*.py` 中 `@pytest.mark.skip` 的函数，其注释即 given/when/then

---

## 0. 现状盘点（避免重复开发）

| 能力 | 状态 | 主要位置 |
| --- | --- | --- |
| app 工厂 / Runtime / 鉴权 / CORS / 巡检 | 已实现 | `app/main.py`、`runtime.py`、`api/deps.py` |
| `/v1/health`、`/v1/manifest`、`/v1/days/{date}` | 已实现 | `api/health.py`、`days.py` |
| `/v1/evaluations`、`/enqueue`、`/progress`、`/cancel` | 已实现 | `api/evaluations.py`、`eval/queue.py`、`eval/executor.py` |
| `/v1/app-version` | 已实现，需配置版本号和下载地址 | `api/app_version.py` |
| `/v1/covers`、`/v1/covers/{id}`（派生+分配） | 已实现 | `api/covers.py`、`covers/` |
| `/v1/userdata` GET/POST（`updatedAt` 裁决） | 已实现 | `api/userdata.py`、`userdata/arbiter.py` |
| 契约导出与双向校验 | 已实现 | `contracts/openapi.yaml`、`tests/test_contract.py` |
| 微信导出管线 | 已实现（独立风格，ruff 已排除） | `backend/exporter/`、`export_wechat_daily.py` |
| 脱敏 6 类 | 已实现 | `app/mask.py`（`mask_text`，6 类正则） |
| 提示词 + AI 客户端 + JSON 解析 | 已实现 | `app/prompts.py`、`app/ai.py`、`prompts/v1.json` |
| 评估执行器（并发/重试/持久化） | 已实现 | `app/eval/executor.py` |
| 评估器健康状态 | 已实现 | `runtime.py`（NOT_CONFIGURED / MODEL_UNAVAILABLE / READY）→ `/v1/health` |
| 双密码接口 + 改密脚本 | 已实现 | `app/gate.py`、`app/api/gate.py`、`ops/set_password.py` |
| 图片上传/下载/引用清理 | 已实现 | `app/api/images.py`、`image` / `image_ref` 表 |
| 每日定时导入 | 已实现 | `app/importer.py`、`ops/daily_import.py`、`ops/com.lingling.daily-import.plist` |

### 批次与依赖

| 批次 | 内容 | 目标用例 | 依赖 |
| --- | --- | --- | --- |
| B1 | 脱敏（mask） | SYS-BACKEND-010/011、SYS-RULE-050/051/052 | 无 |
| B2 | 提示词 + AI 客户端 + JSON 解析 | SYS-BACKEND-005、SYS-BACKEND-012 | B1 |
| B3 | 评估执行器与队列 | SYS-BACKEND-002、SYS-BACKEND-004 | B1、B2 |
| B4 | 双密码接口 + 改密脚本 | SYS-BACKEND-016、SYS-BACKEND-020 | 无（可与 B1 并行） |
| B5 | 图片上传/下载/引用清理 | SYS-F-015 | 无（可与 B1 并行） |
| B6 | 每日定时导入 | SYS-BACKEND-017/018/019、SYS-A-012 | B3 |

建议顺序：B1 → B2 → B3，同时可并行 B4 / B5；B6 在 B3 之后。

### 完成情况（截至 2026-11-26）

> 本小节用于交接与开工前核对；改动后请重跑第 3 节验收命令并更新此处。

**B1–B6 已全部落地并通过验收**，没有遗留 skip 用例：

- 用例 `cd backend && uv run --locked pytest -q` 共 **93 例通过**。DeepSeek 以合成日文件和模拟 HTTP 响应验证。
- 契约包含 **16 条路径、18 项操作**。全部操作经 `tests/test_contract.py` 实际请求校验。
- DeepSeek、应用发布信息与 Bearer Token 的配置方式见 [后端运行配置](../config-reference.md#后端运行配置)。

| 盘点缺口 | 补齐内容 | 依据 |
| --- | --- | --- |
| 缺少应用版本查询 | `GET /v1/app-version` 返回 `version` 与 `downloadUrl` | 技术方案 8.1 |
| 缺少取消评估入口 | `POST /v1/evaluations/cancel` 返回移除的排队任务数，已领取任务继续执行 | 需求 3.4 |
| 首次评估进度与失败原因下发不完整 | 评估查询包含首次运行的任务与安全的 `failReason`，重评失败保留上一份可用结果 | 需求 4.4、6.2、6.3 |
| 执行器绕过 JSON 修复请求 | 启动探测与执行器共用 DeepSeek 客户端，调用层处理退避，解析失败补一次修复 | 技术方案 3.3、3.4 |
| 图片上传幂等和浏览器删除预检 | 生效的幂等键格式为 `条目标识:上传文件的 SHA-256`，超限上传返回 413，CORS 放行引用删除 | 技术方案 3.2、3.10 |
| 定时导入补偿漏掉内容未变的失败日期 | 失败日期重新入队；常驻评估服务启动时单独恢复中断任务 | 需求 3.13、技术方案 3.8 |

| 批次 | 关键文件 | 状态 |
| --- | --- | --- |
| B1 脱敏 | `app/mask.py` | 已完成（5 例转绿） |
| B2 提示词 + AI | `app/prompts.py`、`app/ai.py`、`prompts/v1.json` | 已完成（2 例转绿） |
| B3 执行器 / 队列 | `app/eval/executor.py` | 已完成（2 例转绿） |
| B4 双密码 | `app/gate.py`、`app/api/gate.py`、`ops/set_password.py` | 已完成（2 例转绿） |
| B5 图片 | `app/api/images.py` | 已完成（1 例转绿） |
| B6 定时导入 | `app/importer.py`、`ops/daily_import.py`、`ops/com.lingling.daily-import.plist` | 已完成（4 例转绿） |

实现要点（与下文任务卡的细节差异，以代码为准）：

- AI 客户端：`DeepSeekClient.complete_json` 在首次解析失败时追加一轮「只输出 JSON」修复请求；重试间隔约 2s / 5s / 11s 加抖动；`model_available()` 用于 Runtime 启动时把 `/v1/health` 的 evaluator 置为 `READY` / `MODEL_UNAVAILABLE`（未配置时为 `NOT_CONFIGURED`）。
- 解析校验：`parse_evaluation` 同时接受 camelCase 与 snake_case 字段；30 种情绪做集合校验；summary 与 highlights 按配置截断；校验失败抛 `ValueError`，由执行器置 FAILED 且不写半成品。
- 图片：除上传/下载外，引用增减是独立接口 `POST|DELETE /v1/images/{image_id}/refs/{item_id}`；上传按 `(item_id, image_id)` 幂等，命中直接返回已有 `imageId`。
- 定时导入：`compensation_dates` 的回看窗口是「**过去 `importer.compensationDays` 天，末位为前一天**」（默认 7 天，即昨天 plus 前 6 天）；源文件不存在记 `skipped: 无待处理数据`；单日失败写入 `summary.failures` 并记日志，进程仍以 0 退出；执行摘要追加到 `data/logs/import.log`。

契约纪律不变：以后新增或修改任何路由/响应模型，仍须在 `tests/test_contract.py` 补一次真实调用并重导出 `contracts/openapi.yaml`。

---

## 1. 公用前缀（每个批次先读）

```text
你是 LingLing 单机后端工程师。目标：在 /Users/zhe/Documents/TophantAIGit/HERAPP/backend 实现指定批次的接口与服务，使对应的 skip 用例转绿，且不破坏既有契约与测试。

## 事实来源（冲突时优先级）
1. 需求与技术方案：
   - 技术方案 /Users/zhe/Documents/TophantAIGit/HERAPP/技术方案V1.0.md 第 3 章（3.1–3.13 职责边界、接口契约、评估流水线、提示词、脱敏、日界、定时导入、可靠性、双密码、图片、封面）。
   - 配置项单一出处：/Users/zhe/Documents/TophantAIGit/HERAPP/docs/config-reference.md（ai / importer / image / gate / contentGate / thresholds 分组）。
2. 用例规格：backend/tests/*.py 里 @pytest.mark.skip 的函数，其注释即 given/when/then；断言以注释与 tests/oracle_fixtures.json 为准。
3. 契约：contracts/openapi.yaml 必须与 app.openapi() 完全一致（test_contract 会断言）。

## 工程纪律（务必遵守）
- 应用入口是 create_app(settings) 工厂，进程内单例 Runtime（settings/store/days/covers）。新增路由模块后，在 app/main.py 的 protected 列表里 include_router 并挂 require_token；只有 /v1/health 不需要令牌。
- 请求/响应模型写在 app/api/schemas.py，继承 ApiModel（camelCase 别名、frozen）；所有对外字段 camelCase。改字段即改契约。
- 鉴权、ETag/If-None-Match、range 校验复用 app/api/deps.py 的 require_token / etag_matches / not_modified / check_range。错误码口径：401 UNAUTHORIZED、404 资源不存在、422 用 RequestValidationError 保证响应体同为契约中的 HTTPValidationError。
- 配置一律走 Settings（app/config.py，环境变量读取，越界回落默认值）；服务内部不得出现阈值字面量。新增可配置项要同步 docs/config-reference.md 的键名与默认值。
- 数据库用 app/store/db.py 的 Store（SQLite + _migrate 幂等迁移）；新增表在 _migrate 中建，schema 版本递增；迁移可重复执行、不丢用户数据。
- 幂等与并发：写操作要能在重复请求下得到相同结果；用事务保证计数与引用一致。

## 新增接口/改契约的固定收尾（每个改了路由或模型的批次必做）
1. 在 tests/test_contract.py 的用例里为新接口补一次真实调用（contract 测试要求「声明过的每个操作都被请求校验过」，否则 declared == covered 断言失败）。
2. 重新导出契约：
   cd backend && uv run python -c 'import yaml,sys; from app.main import app; yaml.safe_dump(app.openapi(), sys.stdout, allow_unicode=True, sort_keys=True)' > ../contracts/openapi.yaml
3. uv run pytest、uv run ruff check app、uv run mypy app 全绿。

## 实现用例的方式
- 用例由 tests/generate.py 生成，已存在；实现时删除该条的 @pytest.mark.skip 并写断言，不要用 generate.py --force 覆盖（会还原 skip）。
- 依赖以 pyproject.toml + uv 管理；新增运行时依赖（如 argon2、multipart、HTTP 客户端）要写进 [project].dependencies 并 uv lock。

## 本地运行
cd backend && uv sync
LINGLING_TOKEN=dev-local uv run uvicorn app.main:app --host 127.0.0.1 --port 8765
健康检查：curl -H 'Authorization: Bearer dev-local' http://127.0.0.1:8765/v1/health

## 全局硬约束
- 明文密码/令牌/API Key 绝不落盘、不进日志、不出现在任何响应；比较用常量时间。
- 脱敏只在送 AI 的内存副本上做，本地存储与对话流保留原文。
- 客户端计算派生值（天气/封面等级/高光/情绪色/聚合），后端只产出 AI 原始结果；不要把派生逻辑塞进后端。
- 不改变既有接口的线上字段名与语义；如需扩展只做向后兼容的新增。

## 每批 DoD
- 本批相关 skip 用例全部转绿，原有测试不回归；uv run pytest 全绿。
- 若改动路由/模型：契约已重导出且 test_contract 通过；docs/config-reference.md 已同步；ruff、mypy strict 通过。
- 回报格式：批次号 / 新增或修改文件 / 转绿用例 ID / 契约与配置变更 / 依赖变更 / 已知风险。
```

---

## 2. 逐批任务卡

### B1 · 脱敏（mask）

```text
批次：B1
目标用例：SYS-BACKEND-010、SYS-BACKEND-011、SYS-RULE-050、SYS-RULE-051、SYS-RULE-052（tests/test_mask.py 中全部 skip）
需求：REQ-16-36，章节 6.5、3.5

任务：
1. 新建脱敏模块（如 app/mask.py），提供 mask_text(text: str) -> str，在内存副本上把 6 类结构化敏感信息替换为占位标识：
   - 手机号 (?<!\d)1\d{10}(?!\d)
   - 身份证号 (?<!\d)\d{17}[\dXx](?!\d)；末位 X 大小写都识别；18 位纯数字判为身份证号
   - 银行卡号 (?<!\d)\d{16,19}(?!\d)，必须在身份证之后匹配，避免误吞
   - 邮箱：标准邮箱整体替换（整个邮箱作为一个对象，不切开）
   - 详细地址：省市区关键字 + 门牌号数字组合，识别偏保守
   - 验证码：仅替换与「验证码」「码」相邻的 4-8 位数字，分隔符支持冒号/空格/「是」「为」；字样本身保留
   匹配顺序按 3.5：身份证 → 银行卡 → 手机号 → 验证码 → 邮箱 → 地址（长模式优先）；若与 SYS-RULE-050 的「邮箱先行、整体替换」「身份证先于银行卡」冲突，以 tests/oracle_fixtures.json 的 mask 期望值为准并保证两条都过。
2. 姓名、昵称、城市名（无门牌号）、订单号/价格/年份等普通数字保留原文。
3. 保证原文本对象不被修改（local 存储、对话流、字数统计都基于原文）。
4. 实现 tests/test_mask.py 的 5 条断言（删除 skip）；oracle 用例从 tests/oracle_fixtures.json 读取。
5. 脱敏是后续提示词组装的唯一入口，函数签名与返回保持纯函数、无 I/O，便于被 app/prompts 调用。

DoD：5 条用例转绿；脱敏顺序由单测锁定；送 AI 用脱敏文本、落盘用原文；oracle 全过。
回报：见公用前缀。
```

### B2 · 提示词组装 + AI 客户端 + JSON 解析

```text
批次：B2
目标用例：SYS-BACKEND-005、SYS-BACKEND-012（tests/test_ai_client.py、tests/test_prompt.py）
需求：REQ-16-13、REQ-16-36，章节 6.2、6.6、3.3、3.4

任务：
1. 提示词模板：新建 prompts/v1.json（角色、输入说明、评分规则、输出示例）。稳定前缀（系统提示 + 输出示例）在前、变动内容（日期、参与者、互动统计、消息序列）在后，以命中前缀缓存。版本号写入每条评估记录（promptVersion 取配置 ai.promptVersion，默认 v1）。
2. 提示词组装 app/prompts.py：文本消息传 mask_text 后的文本；图片/语音/视频/红包/转账/通话等非文本消息传对应「类型占位符」，各条数照常计入互动统计、字数计 0；提示词仅要求模型输出 JSON 本体（json_object 模式）。
3. AI 客户端 app/ai.py（DeepSeek）：POST {ai.baseUrl}/chat/completions，model 取 ai.model（默认 deepseek-flash），response_format=json_object；超时、429/5xx 指数退避加抖动、上限 3 次（序列约 2s/5s/11s）。启动时可调 {ai.baseUrl}/models 校验 model 可用性，不可用时把 /v1/health 的 evaluator 字段从 NOT_CONFIGURED 改为可区分的状态（如 MODEL_UNAVAILABLE），避免整批失败才发现。
4. 解析与校验（单日纯函数，供执行器调用）：
   - 三级 JSON 解析：直接 json.loads → 剥离 markdown 围栏/首尾噪声重试 → 追加一轮「只输出 JSON 本体」修复调用；空白内容按失败处理。
   - 字段校验：三分数 0-100 整数；emotionType 命中 30 种之一（来自 ling_core 枚举，后端只做集合校验，不重算）；summary 截断 120 字；highlights/funMoments 各截断 3 条。校验失败走失败路径，不写半成品。
   - 解析/校验最终失败返回 FAILED 且不写入部分结果（SYS-BACKEND-005）。
5. 配置：ai.baseUrl、ai.model、ai.apiKey、ai.promptVersion、ai.concurrency、ai.maxDatesPerSync 与 docs/config-reference.md 对齐；Key 只从环境/安全配置读，不打印。
6. 实现 tests/test_prompt.py::test_sys_backend_012、tests/test_ai_client.py::test_sys_backend_005（删 skip，DeepSeek 调用在测试里替换为录制响应，不产生费用）。

DoD：2 条用例转绿；非文本占位符与条数/字数规则正确；解析失败置 FAILED 且可重试；模型不可用时 /v1/health 报告。
回报：见公用前缀。
```

### B3 · 评估执行器与队列

```text
批次：B3
目标用例：SYS-BACKEND-002、SYS-BACKEND-004（tests/test_queue.py 中 2 条 skip；test_sys_backend_001、test_sys_backend_008、test_sys_rule_053 已实现，勿改坏）
依赖：B1（mask）、B2（提示词与单日评估函数）
需求：REQ-16-34，章节 6.3、3.3、3.8

任务：
1. 执行器 app/eval/executor.py：从 eval_queue 按日期倒序取任务；用 asyncio.Semaphore(3) 限制同时在途 AI 请求 ≤3；并发数取 ai.concurrency（1-5，取 0 或 6 回落默认 3 并告警）。
2. 对每个日期调用 B2 的单日评估函数（脱敏→提示词→AI→三级解析→字段校验→写库），成功后写 daily_evaluation、evalVersion += 1、队列状态置 done。
3. 失败处理：单日期按配置重试；重试耗尽置 FAILED 并记录失败原因，队列继续执行后续任务；失败日期出现在后续 H7 失败列表的数据里（后端只需正确落 FAILED 状态与原因）。
4. 持久化与恢复：队列状态持久化在 SQLite；进程重启时把残留 running 重置为 queued 续跑（3.8 可靠性）。进度 /v1/evaluations/progress 的 queued/running/done/failed 随之正确。
5. 跳过规则复核：消息条数 0 与进行中日期不入队、不产生评估记录（入队侧已实现，执行器侧再兜底一次）。
6. 生命周期：执行器在 Runtime 启动后拉起、关闭时优雅停止；失败用日志记录，不影响 asyncio 巡检循环。
7. 实现 tests/test_queue.py 的 test_sys_backend_002（并发上限、配置越界回落）、test_sys_backend_004（重试耗尽置 FAILED、队列续行）（删 skip）。

DoD：2 条用例转绿；并发 ≤3；重试耗尽不中断队列；重启续跑；progress 计数正确。
回报：见公用前缀。
```

### B4 · 双密码接口 + 改密脚本

```text
批次：B4
目标用例：SYS-BACKEND-016、SYS-BACKEND-020（tests/test_gate.py 全部 skip）
需求：REQ-16-43、REQ-16-55，章节 3.9、3.10、12.4

任务：
1. 数据表：在 app/store/db.py 的 _migrate 中新增 gate 与 content_gate 两张单行表，字段 {scope, password_hash, salt, algo, updated_at}；两表独立，schema 版本递增且迁移幂等。
2. 密码服务 app/gate.py：argon2id（时间成本 3、内存 64 MB、并行度 1）；每次改密生成 16 字节随机盐（base64 存储）；提供 hash_password(password, salt) 与 upsert(scope, password)。
3. 接口 app/api/gate.py（挂 require_token）：
   - GET /v1/gate → {passwordHash, salt, algo, updatedAt}
   - GET /v1/content-gate → 结构同 /v1/gate，取值独立
   响应体绝不含明文；结构 camelCase。
4. 改密脚本 ops/set_password.py：
   - 参数 --scope gate|content --password '<新密码>'
   - 校验长度 ≥8 且含字母与数字；缺少 --scope 直接报错、不默认写入任一表
   - 按 scope 写入对应表并更新 updatedAt
   - 输出生效说明（各端下次成功同步后生效），并一并打印四项目标端配置值：gate.defaultPasswordHash/gate.defaultSalt、contentGate.defaultPasswordHash/contentGate.defaultSalt
   - 明文不落盘、不进日志、不进配置文件
5. 配置：gate.password / contentGate.password 作用域为后端；hashAlgo 固定 argon2id。与 docs/config-reference.md 对齐。
6. 依赖：新增 argon2（argon2-cffi）运行时依赖并 uv lock。
7. 在 tests/test_contract.py 增加 /v1/gate、/v1/content-gate 的真实调用并重导出契约；实现 test_gate 两条断言（删 skip）：同一明文两次改密盐/哈希不同；两 scope 相同明文库中哈希不同；改一个不影响另一个；响应无明文；重启后密码不变。

DoD：2 条用例转绿；两 scope 独立；无明文泄露；契约与配置同步；契约测试覆盖新路由。
回报：见公用前缀。
```

### B5 · 图片上传 / 下载 / 引用清理

```text
批次：B5
目标用例：SYS-F-015（tests/test_image.py）
需求：REQ-16-51，章节 3.10、3.12

任务：
1. 数据表（_migrate 新增，幂等）：
   - image {image_id, content_hash(唯一索引), bytes, width, height, ref_count, unreferenced_at, created_at}
   - image_ref {item_id, image_id, created_at}，主键 (item_id, image_id)
2. 存储布局：backend/data/images/ab/cd/<hash>（原图 JPEG）与 <hash>_thumb（缩略图，长边 image.thumbEdgePixels 默认 320、质量 75）；按内容哈希前四位分 256 桶。
3. 接口 app/api/images.py（require_token）：
   - POST /v1/images：multipart/form-data 上传压缩后 JPEG，表单带 idempotencyKey（条目标识 + 内容哈希）；命中 (item_id, image_id) 直接返回已有 imageId，不写文件、不改计数；否则落盘并用 Pillow 生成缩略图，返回 {imageId, contentHash, width, height, bytes}。
   - GET /v1/images/{imageId}：返回原图字节；?variant=thumb 返回缩略图；响应头带 ETag（取 contentHash）与 Cache-Control。
4. 引用维护：条目写入 imageId 时插入 image_ref 并 ref_count+1；条目删除图片/替换图片/条目删除时删引用并 ref_count−1；两步同事务，保证 ref_count == 引用行数。
5. 延迟清理：引用降为 0 时记录 unreferenced_at，不立即删；引用在保留期内恢复则清空 unreferenced_at 原地复用；每日巡检（Runtime.inspect）清理 unreferenced_at 早于 image.unreferencedRetentionDays（默认 7 天）的文件与记录。
6. 依赖：新增 python-multipart（FastAPI 解析 multipart）并 uv lock。
7. 实现 tests/test_image.py::test_sys_f_015（删 skip）：删除图片解除引用、替换即替换旧图解除引用、无引用由巡检清理。
8. 在 tests/test_contract.py 增加两个图片接口调用并重导出契约。

DoD：SYS-F-015 转绿；ref_count 与引用行数一致（巡检校验）；内容哈希去重；延迟清理保留期正确；契约同步。
回报：见公用前缀。
```

### B6 · 每日定时导入

```text
批次：B6
目标用例：SYS-BACKEND-017、SYS-BACKEND-018、SYS-BACKEND-019（tests/test_daily_import.py 全部 skip），以及 tests/test_importer.py::test_sys_a_012（清单/日文件解析与容错）
依赖：B3（入队/评估可用）；复用 backend/exporter/（导出管线与日文件格式）
需求：REQ-16-53、REQ-16-54、REQ-16-04，章节 3.6、3.7、3.13

任务：
1. 导入逻辑（app/importer.py 或复用 exporter/dayfile）：解析导出文件 → 按 importer.timezone 归入日期 → 写 days/{date}.json → fileHash = messages 规范化序列化 SHA-256（不含 syncedAt 等易变字段）→ 更新 manifest version 与该日 etag → 变更日期入评估队列。fileHash 未变则跳过评估。
2. 定时任务 ops/daily_import.py（launchd 以独立进程启动，不常驻）：
   - 窗口末位为「前一天」而非当天（按 importer.timezone，01:00 执行，给跨日界末尾消息留落盘余量）。
   - 补偿范围：回看过去 importer.compensationDays 天（默认 7，1-30，末位为前一天）内「日文件缺失、评估非 SUCCESS、或 fileHash 变化」的日期；SUCCESS 且 fileHash 未变则跳过，范围外不扫描；天数取自配置，不硬编码。
   - 读 importer.exportDir（默认 ~/LingLing/export）下该日导出文件：不存在 → 记「无待处理数据」并以成功退出码结束（不记失败）；存在 → 执行导入流程。
   - 单日期失败不中断其余日期；失败日期与原因写日志。
   - 写一行执行摘要进巡检日志（处理日期、是否跳过、评估结果、失败原因）。
3. 幂等：重复执行、launchd 补跑、补偿与前一天重叠均不产生副作用（导入覆盖写日文件，fileHash 未变不入队）。
4. 调度：新增/更新 launchd plist，StartCalendarInterval=01:00，RunAtLoad 视需要；ops/install_schedule.sh 安装。
5. 解析容错（SYS-A-012）：合法清单/日文件按日期、版本、参与者、消息序列正确解析；字段缺失的日文件使该日期进入失败列表并记录原因；单日期失败不中断其余同步。
6. 实现 tests/test_daily_import.py 三条 + tests/test_importer.py 一条断言（删 skip）。

DoD：4 条用例转绿；回看窗口（末位为前一天）口径正确；缺失文件=成功退出；重复执行幂等；失败隔离；launchd 01:00 配置就位。
回报：见公用前缀。
```

---

## 3. 验收与收尾命令

每个批次完成前执行：

```bash
cd backend
uv sync
uv run pytest                 # 本批相关 skip 已删、断言通过、无回归
uv run ruff check app
uv run mypy app
# 若改了路由/模型，重导出契约：
uv run python -c 'import yaml,sys; from app.main import app; yaml.safe_dump(app.openapi(), sys.stdout, allow_unicode=True, sort_keys=True)' > ../contracts/openapi.yaml
```

仓库根再跑一次整体一致性：

```bash
bash tests/run.sh --quick     # 含 validate / check_generated / check_enums / check_rule_literals / check_config / check_wireframe_ui
```

契约纪律：新增或修改任何路由/响应模型，必须同时在 `tests/test_contract.py` 补一次真实调用并重导出 `contracts/openapi.yaml`，否则 `declared == covered` 断言失败。

回报统一格式：`批次号 / 新增或修改文件 / 转绿用例 ID / 契约与配置变更 / 依赖变更 / 已知风险`。
