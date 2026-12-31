# 核心业务接口与本机联调

本页对应已实现的 [Laravel Go App 路由](../../server/routes/api.go)、[后台路由](../../server/routes/admin.go)、[React 请求](../../server/resources/js/admin-api.ts) 和 [Flutter 账本](../../lib/features/operations/ledger.dart)。[全量接口设计](../server-api.md) 仍包含未开发的接口，不能用它判断上线情况。

## 在当前工作区试用

| 入口 | 用途 |
| --- | --- |
| [Flutter Web](http://127.0.0.1:18083/preview/core/index.html) | 使用内置示例账号登录。可选“账号密码登录”，点击输入框自动填入示例信息 |
| [管理后台](http://127.0.0.1:18083/admin) | 使用本机口令登录。默认口令文件为 `server/storage/framework/preview-admin.key`，配置 `PREVIEW_ADMIN_PASSWORD` 时以配置为准 |
| [陪伴师](http://127.0.0.1:18083/admin/companions)、[钱包](http://127.0.0.1:18083/admin/wallet)、[服务订单](http://127.0.0.1:18083/admin/service)、[工单](http://127.0.0.1:18083/admin/tickets) | 查看记录并处理申请、提现、订单争议、动态和客服工单 |
| [操作日志](http://127.0.0.1:18083/admin/logs) | 点击单号，按时间查看操作方、变更前后的状态和意见 |

本机 18083 使用独立演示库 `meeting_demo`。18082 供集成测试使用，18081 为旧版内存测试。PostgreSQL 仅监听 `127.0.0.1:55439`。这些库位于本工作区忽略的 `build/core-pg-data`，重启应用不会清空，删除 build 或执行 flutter clean 可能丢失数据。请勿放入正式数据。

服务停止后，可在项目根目录执行 `pwsh -File tool/serve_core.ps1`。加 `-Tests` 启动专用测试服务。脚本仅适用于已有本地测试实例的工作区，默认不迁移。新拉取的仓库按下文准备 PostgreSQL 和资源。

### 试一笔完整订单

1. 用普通窗口和无痕窗口分别打开 Flutter Web，形成两个独立设备。不要在同一浏览器会话开两个普通标签模拟不同用户。
2. 在设备 A 的「我的」完成本地认证，提交陪伴师申请。在后台「陪伴师审核」通过，再在 A 提交技能，审核通过后开启接单。
3. 设备 B 打开「我的订单 → 可接单的陪伴师」，选择 A 的技能下单。后台也可查看新订单。买家可用金币减少，预留金额增加。
4. A 在「我接的」接单、开始、完成。B 展开订单，确认结算或提交申诉。确认或驳回申诉后按订单金币的 70% 向 A 记模拟钻石，向下取整。退款后不发放分成。当前需手动确认，没有自动结算时限。
5. 也可在示例用户的个人主页下单。仅示例服务方的订单可由「服务订单」页面模拟接单、拒单、开始和完成。两个独立设备之间的订单由服务方本人操作。

## 启用方式

服务端默认关闭，只有 `APP_ENV=local` 或 `testing` 且 `CORE_API_ENABLED=true` 时可用。使用独立的 PostgreSQL 开发库，在 server 目录设置当前进程的 DATABASE_URL，再运行以下命令。请先核对目标库，服务启动不会自行迁移。

```powershell
Set-Location server
$env:CORE_API_ENABLED = 'true'
$env:SESSION_DRIVER = 'memory'
$env:CACHE_STORE = 'memory'
$env:APP_URL = 'http://127.0.0.1:18083'
go run . migrate:status
go run . migrate
npm run build
go run . serve --host 127.0.0.1 --port 18083
```

Flutter 默认仍可离线运行。联调构建保留 `USE_MOCK=true`，单独开启 `CORE_API`。Web 使用当前站点，Android 官方模拟器通过 `10.0.2.2` 访问宿主机。下列命令从仓库根目录执行。Web 旧版预览若要重新构建，应先构建父目录，再构建 core 子目录。

```powershell
flutter build web --base-href /preview/core/ --output server/public/preview/core --dart-define=CORE_API=true --no-web-resources-cdn --web-content-hash
flutter run --dart-define=CORE_API=true --dart-define=PREVIEW_URL=http://10.0.2.2:18083
```

Web 入口页内嵌 Flutter 启动配置。`--web-content-hash` 让更新过的脚本和资源使用新文件名，重新构建后刷新预览页即可加载新版。若在静态服务器或代理上部署，请为 `index.html` 设置 `Cache-Control: no-cache`，方便浏览器重新验证入口页。

也可用 `adb reverse tcp:18083 tcp:18083` 配合 `PREVIEW_URL=http://127.0.0.1:18083`。仅调试构建为回环地址和模拟器宿主地址开放明文 HTTP。不要向局域网或公网暴露此服务。

## App 接口

前缀为 `/api/v1`。使用 `POST /preview/sessions` 和空 JSON 对象取得设备令牌，后续携带 `Authorization: Bearer <token>`。这是本地设备身份，暂未接入正式用户登录、实名认证、声音鉴定或短信网关。清除设备凭证会生成新账户。客户端不会上传整本账本、聊天记录或私聊内容。

除会话外，所有写请求使用 JSON，携带长度 1 至 128 的 `Idempotency-Key`。同一设备同一键重试原请求将返回首次结果，更换业务、单号或参数返回 409。拒绝余额不足、无效档位等请求时不写流水。时间戳在业务记录中为毫秒，在订单和账务详情中为 ISO 8601。

| 方法及路径 | 输入或返回 |
| --- | --- |
| `GET /me/operations` | 返回本人 wallet 和 rows，包含我下的和我接的订单。App 定时拉取，收到写入回执后立即刷新 |
| `GET /companions` | 返回其他已通过技能审核且开启接单的设备、服务和单价 |
| `POST /companion/applications` | agreed、phoneVerified、identityVerified、voiceVerified 均需为 true。演示认证由本地提供，驳回后等待 15 天 |
| `POST /companion/skills` | service、intro、rate、agreed、voiceVerified。资费为每分钟 1 到 9999 金币 |
| `POST /companion/availability` | enabled 为布尔值，需先通过技能审核 |
| `POST /orders` | sellerId、service、maxMinutes、可选 rate。价格以服务端为准，传入 rate 时用于检查报价是否过期。常规服务支持 5、10、15、30 分钟，示例游戏按每局 15 分钟计费 |
| `GET /orders`、`GET /orders/{id}` | 只允许买卖双方读取。列表使用 cursor、limit，返回 items 和可选 nextCursor。status 为通用状态，stage 为客户端展示的细分状态 |
| `POST /orders/{id}/decision` | 买家可 cancel、confirm 或 appeal，申诉需要 reason。卖家可 accept、reject、start、finish |
| `GET /wallet` | balance 为金币总额，available 为可用金币，reserved 为预留金币，diamonds 为可用钻石，frozen 为冻结钻石 |
| `GET /wallet/entries` | 使用 cursor、limit 查询逐笔流水。delta 为可用金币变动，另有 reservedDelta、diamondsDelta、frozenDelta 和变动后的余额 |
| `GET /wallet/packages` | items 中含 id、priceFen、coins、bonus。coins 含赠送金额 |
| `POST /wallet/recharges`、`GET /wallet/recharges/{id}` | 提交 packageId 和 provider。仅模拟到账，服务端校验套餐，未接支付回调 |
| `POST /wallet/withdrawals` | diamonds 至少 100，provider 为支付宝或银行卡，identityVerified 为 true。申请时冻结，通过时扣除冻结，驳回时返还 |
| `POST /wallet/exchanges` | diamonds 为正的 10 的倍数，每 10 钻石兑换 9 金币 |
| `POST /wallet/purchases` | category 为装扮名或开通会员。会员另传 months、provider，钻石支付校验余额。第三方付款仅模拟 |
| `POST /wallet/rewards` | category 指定签到、任务或模拟邀请，服务端确定奖励及可领取次数。欣赏任务以演示用户 ID 列表 profileIds 作模拟依据 |
| `POST /gifts` | gift、count、people、target。校验礼物价格和数量，用于主页、动态和语音房的模拟消费。收礼方真实分账未接入 |
| `POST /tickets` | category、content。支持 support、appeal、security、post、report。注销只提交审核记录，不删除账号 |

### 后台接口

前缀为 `/api/admin/v1`，与 App 令牌隔离。沿用 [后台登录与 CSRF](admin-api.md)。后台请求不能携带 App Authorization 头。管理页面每 4 秒刷新列表，概览及日志每 5 秒刷新。管理接口不接受设备提交的审核人或时间。

| 方法及路径 | 用途 |
| --- | --- |
| `GET /overview` | 当前账户数、接单中人数、待审单量、订单、申诉、工单、累计模拟充值 |
| `GET /events` | 使用 recordId 过滤，before 翻页，每页最多 50 条。返回 items 和可选 next |
| `GET /{section}/records` | section 限 companions、wallet、service、tickets，返回该业务的 rows |
| `POST /{section}/records/{id}/reviews` | status 及必填 note，最多 160 字。跨业务单号返回 404，过期或已处理的操作返回 409 |

入驻和技能可选已通过或已驳回。提现可选已打款或已驳回。订单申诉可选已退款或申诉驳回。客服、动态等可选已处理或已驳回。示例服务方可按流程切换待服务、已拒绝、服务中、已完成。

### 数据和验证边界

- 前向迁移使用 ops_accounts、ops_records、ops_wallet_entries、ops_events、ops_request_keys。钱包初值为 2026 金币和 1500 钻石。状态、账务、审计和幂等结果在同一事务中写入。跨账户业务按固定顺序锁定账户。
- 这五张联调表与全量设计分开。[实时语音](rtc.md)使用独立的 App 路由和内存会话，无需新增表。未接正式支付、IM、管理员账号、角色或 RBAC。聊天继续使用本地 Mock，其他标记为本机示例的后台列表和系统设置仍使用示例数据。
- 进入 server 目录执行 `go test ./...`、`go vet ./...`、`npm run types:check`、`npm run check`。仓库根目录执行 `flutter analyze --no-pub`、`flutter test --no-pub`。
- 启动独立 18082 测试服务后，在根目录执行 `flutter test --no-pub test/core_link.dart`。测试会创建模拟设备、订单和流水，包含并发充值、并发提现、两端权限、跨设备下单、结算和退款。不要将测试端口指向试用库或正式库。
