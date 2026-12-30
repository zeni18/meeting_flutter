# 花选 Flutter 服务端接口设计 · 0.3.0

[全部 91 个操作与关联表](backend/operations.md) · [OpenAPI 3.0.3](openapi.json) · [业务约束和请求示例](backend/extensions.md) · [数据库字典](backend/dictionary.md) · [高清 ER 图](backend/er.png)

本文面向自建服务端，依据 Flutter、Mock 和界面实测整理。未访问原版服务端。导入 Apifox、Postman 或 Swagger Editor 后，按 operationId 查找操作。服务器地址、演示号码和凭据均为占位数据。

| x-stage | 操作数 | 依据 |
|---|---:|---|
| flutter | 14 | 通过仓库层记录的基础请求和响应，时间统一为固定示例值。附件、未读及置顶字段属于扩展设计 |
| mock | 2 | 已在 Mock 调用的删除路径，线上约定只影响本人 |
| proposed | 75 | 按界面与业务流程设计，尚未接入 Flutter 或真实服务端 |

每项操作的 `x-tables` 对应 [建表脚本](backend/schema.sql)。有 SQL 示例的操作额外标记 `x-sql-statements`，对应 [预处理语句](backend/queries.sql)。服务层负责补全签名媒体地址、参数校验和事务边界。

## 接口边界

本设计包含 90 个 App 操作和 1 个支付适配器事件。App 使用 `/api/v1`，支付回调预留 `/api/callback/payments/{provider}/events` 并单独验签。正式支付和账户服务尚未接入。React 后台使用独立会话与 `/api/admin/v1` 前缀，审核入口不进入 Flutter 客户端契约。

当前本地演示可运行的接口分别见 [Flutter 联调接口](backend/preview-app-api.md) 和 [React 管理接口](backend/admin-api.md)。

## 传输约定

- API 地址为 HTTPS 源站加下表路径，路径已含 `/api/v1`。请求体和响应体均为 UTF-8 JSON。成功统一返回 HTTP 200 和表中的对象，不加 data 或 code 外层。删除成功也要返回 JSON。
- 短信、注册、登录和短信重设密码允许匿名访问。支付适配器事件单独验签。其余请求携带 `Authorization: Bearer <accessToken>`。服务端根据凭证确定当前用户，限制会话、消息、匹配任务的访问范围。客户端不提交当前用户 ID。
- 公开 ID 为 1 到 64 位 ASCII 字母、数字、下划线或连字符。时间使用 ISO 8601 UTC，例如 `2026-01-01T12:00:00Z`。余额和价格使用非负整数，流水允许负数。必填字段见各模型 required，空列表用 `[]`，缺省简介和语音用空字符串。列表统一为 `{"items":[]}`。
- 基础接口无分页参数。扩展列表支持 cursor 与 limit 时建议默认 20 条、最多 100 条，结束时省略 nextCursor。推荐、动态、会话和私聊只消费一次返回的列表。联调先使用小数据集。大规模上线前需约定分页、消息补拉及去重。
- Web 联调需允许实际前端源站的跨域请求、Authorization 和 Content-Type 头，以及 GET、POST、PUT、PATCH、DELETE、OPTIONS 方法。音频 CDN 同样需要支持对应来源。

## Flutter 基础接口索引

| 方法及路径 | 输入 | 成功响应 | 调用场景 |
| --- | --- | --- | --- |
| POST /api/v1/auth/sms | phone | retryAfterSeconds | 短信发送成功，按返回秒数倒计时 |
| POST /api/v1/auth/login | phone、code | accessToken | 登录后立即请求 /me |
| GET /api/v1/me | 无 | Profile | 恢复登录及我的页面 |
| DELETE /api/v1/auth/session | 无 | {"ok":true} | 使本次登录失效，客户端清除令牌 |
| GET /api/v1/profiles | 可选查询参数 q | items 为 Profile 数组 | 推荐、搜索 |
| GET /api/v1/profiles/{id} | 对方用户 ID | Profile | 个人主页与私聊标题 |
| GET /api/v1/rooms | 无 | items 为 Room 数组 | 房间大厅，按推荐顺序返回 |
| GET /api/v1/moments | 无 | items 为 Moment 数组 | 广场，按创建时间降序 |
| GET /api/v1/conversations | 无 | items 为 Conversation 数组 | 消息列表，按最后一条消息时间降序 |
| GET /api/v1/conversations/{id}/messages | 对方用户 ID | items 为 Message 数组 | 私聊记录，时间升序 |
| POST /api/v1/conversations/{id}/messages | 对方用户 ID，正文 text | Message | 发送一条文字消息 |
| POST /api/v1/matches | type、requirement | Match | 发布陪伴需求 |
| GET /api/v1/matches/{id} | 匹配任务 ID | Match | 等待中轮询，获得候选人 |
| DELETE /api/v1/matches/{id} | 匹配任务 ID | {"ok":true} | 取消任务，重复取消成功 |

## 核心关系

每个方框列出英文表名和中文表注释。以房间收藏为例，每条收藏记录对应一名用户和一个房间。一个用户可以收藏多个房间，一个房间也可以被多名用户收藏。

<!-- er:overview -->

```mermaid
erDiagram
    accounts["accounts<br/>用户账号"]
    auth_sessions["auth_sessions<br/>登录会话"]
    sms_challenges["sms_challenges<br/>短信验证码"]
    profiles["profiles<br/>用户资料"]
    follows["follows<br/>用户关注关系"]
    profile_labels["profile_labels<br/>用户标签与技能"]
    moments["moments<br/>广场动态"]
    rooms["rooms<br/>语音房间"]
    room_presence["room_presence<br/>房间在线成员"]
    room_favorites["room_favorites<br/>房间收藏"]
    conversations["conversations<br/>双人私聊会话"]
    messages["messages<br/>私聊消息"]
    match_requests["match_requests<br/>陪伴匹配任务"]
    match_candidates["match_candidates<br/>匹配候选人"]

    accounts ||--o{ auth_sessions : "建立会话"
    accounts ||--o| profiles : "建立资料"
    profiles ||--o{ profile_labels : "添加标签或技能"
    profiles ||--o{ follows : "发起关注"
    profiles ||--o{ follows : "被关注"
    profiles ||--o{ rooms : "创建房间"
    rooms ||--o{ room_favorites : "被收藏"
    profiles ||--o{ room_favorites : "收藏房间"
    rooms ||--o{ room_presence : "容纳成员"
    profiles ||--o{ room_presence : "进入房间"
    profiles ||--o{ moments : "发布动态"
    profiles ||--o{ conversations : "成员 A"
    profiles ||--o{ conversations : "成员 B"
    conversations ||--o{ messages : "包含消息"
    profiles ||--o{ match_requests : "发起匹配"
    profiles ||--o{ match_candidates : "作为候选人"
    match_requests ||--o{ match_candidates : "列出候选"
```

<!-- /er:overview -->

## 开发顺序与联调规则

### 1. 登录和恢复

手机号为以 1 开头的 11 位数字字符串，验证码为 4 位数字字符串，保留前导零。短信接口返回正整数秒数。演示模式只使用 13800000000 和 1234，填满四位后自动提交，不发送短信。真实服务需使用自己的短信供应商、频控、过期和一次性校验逻辑，不返回验证码，不接受演示凭证。

客户端收到 token 后先拉取当前账号，成功后写入安全存储。重启时带令牌访问 /me。401 会清理当前令牌并返回登录，其他网络故障可重试。本版没有 refresh 接口，示例查询假设已存在完成资料建档的账号。原版手机号页提示未注册号码验证后自动建号。当前 Mock 仅支持固定示例账号，扩展注册和资料补全见 register 与 editProfile。服务端需支持令牌过期及注销撤销。

### 2. 推荐、资料和动态

Profile 包含 id、name、avatar、bio、tags、online、coinsPerMinute、voiceUrl。avatar 是当前客户端插画编号，演示值为 1 到 7。voiceUrl 在 Mock 中为 asset: 开头的本地音频，线上为客户端可直接播放的 HTTPS URL，无录音传空串。价格仅展示。

q 可省略或传空串，最多 30 个字符。按昵称、ID 或任一标签子串匹配，忽略英文大小写，排除当前账号。搜索还会复用房间大厅列表，在客户端按房间 ID 精确匹配，忽略英文字母大小写。Moment 包含 id、author（完整 Profile）、text 和 createdAt。

0.2 新增的 Profile 必填字段包括 age（整数）、gender（女生或男生）、role（陪伴师或消费用户）、city（可空字符串）、tone（音色）、skills（技能字符串数组）、verified（实名标识）、newcomer（新人）和 nearby（附近）。后面三个字段为布尔值。客户端在推荐列表上按身份、性别、年龄、技能、单价和音色组合过滤。单价分为小于 30、30 到 60 含两端、大于 60。活跃暂按 online 处理，附近只读 nearby，不请求定位。

房间列表 Room 提供 id、title、category、avatar（同 Profile 的本地插画编号）、popularity（人气整数）、participants（当前人数）和 playing、favorite、friends、owned 四个布尔字段。分别表示游戏中、已收藏、好友在玩、本人所有。后面三个标识由服务端按当前登录用户计算。页面本地切换热门、游戏、好友在玩、收藏和我的房间。Mock 模式下，客户端路由 `/rooms/:id` 复用大厅数据，房间内的麦位、成员、公屏、礼物和收藏变更仅保存在本地内存。没有进房、建房、实时语音或扣费请求。

### 3. 私聊

私聊路径中的 id 始终为对方用户 ID，不是会话 ID。尚无记录返回空列表。发送正文示例为 `{"text":"一起听歌吗？"}`，去掉两端空白后长度为 1 到 500。以服务端确认的消息 ID、senderId、text、sentAt 为准。首条消息自动建立会话，Conversation 包含 peer 和 lastMessage。写入成功后客户端会重新拉取消息并刷新会话摘要。

Mock 把消息存在当前进程内，不会真实投递。已读游标、未读汇总已加入扩展设计。实时下行、离线推送和第三方 IM 回调尚未接入。接入 IM 前需明确消息数据归属，避免重复写入。

#### 图片与语音的本地演示

Flutter 的 Mock 复用私聊消息路径。文字请求仍只传 `text`。图片和语音额外使用下表字段，列表用响应中的 `text` 做摘要。

| type | Mock 请求字段 | 响应摘要 |
| --- | --- | --- |
| image | mediaUrl 为本机照片或内置示例的地址 | [图片] |
| voice | mediaUrl 为录音地址，durationSeconds 为 1 至 60 的整数 | [语音] |

手机文件和浏览器临时地址仅在当前设备可用。关闭 Mock 后，客户端会阻止这两类请求。服务端接入时应先上传文件，返回与当前用户绑定的 `mediaId`，发消息时提交 mediaId、type 和 clientId。服务端校验归属、格式、大小和录音时长，在读取时向会话成员返回临时访问地址。已定义 MediaMessage 和 send_media 示例，真实上传、审核和投递待开发。

#### 会话管理和亲密互动

当前 Mock 额外支持两种删除动作。关闭 Mock 后，仓库层会拦截这些调用。

| 请求 | 本地行为 |
| --- | --- |
| `DELETE /api/v1/conversations`，请求体 `{"ids":["u1","u3"]}` | 按对方用户 ID 删除本地会话及消息，系统通知由客户端单独处理 |
| `DELETE /api/v1/conversations/{id}/messages/{messageId}` | 删除指定消息，并刷新会话摘要。删除最后一条后该会话从列表消失 |

两者成功时返回 `{"ok":true}`。后端接入前需区分仅本人隐藏与双方撤回，当前删除不代表撤回。置顶、备注、拉黑、通知偏好和好友申请仅保存在当前客户端运行期间，举报只在本地校验。亲密互动、亲密规则与举报须知目前均由 Flutter 渲染，无网页接口请求。亲密值为示例数据，规则页展示的最近 30 天累计值、每日上限和等级阈值未用于实际结算。

### 4. 匹配

发布请求示例为 `{"type":"听歌","requirement":"一起分享歌单"}`。type 枚举为聊天、听歌。requirement 必传，允许空串，最多 100 个字符。返回示例为 `{"id":"r2","status":"waiting","candidates":[]}`。

| 状态 | 服务端响应 | 客户端行为 |
| --- | --- | --- |
| waiting | 已受理，候选为空 | 前一次响应后约 1 秒再查询，可取消 |
| ready | 候选为 Profile 列表，无人匹配时也可为空 | 停止轮询，支持试听、查看资料、发消息、重新匹配 |
| cancelled | 已取消，候选为空 | 停止轮询，可重新发布 |

Mock 在第二次查询时按在线状态及类型筛选，不处理自由文本语义。服务端需自行完成匹配并设置任务超时，无候选时结束为 ready 和空数组。查询应为只读，避免用查询次数推进业务。取消与就绪并发时建议以取消为准，已取消任务不得重新变为就绪。通过陪伴首页的「滴个陪伴」打开匹配页。离开该页面会停止轮询，主动点取消才会发送取消请求。

## 错误处理

统一示例为 `{"code":"INVALID_CODE","message":"验证码无效或已过期"}`。message 会展示给用户，不包含内部堆栈或凭证。

| HTTP | code | 约定 |
| --- | --- | --- |
| 400 | INVALID_ARGUMENT、INVALID_CODE | 校验失败，允许更正后提交 |
| 401 | UNAUTHORIZED | 当前会话失效 |
| 404 | NOT_FOUND | 目标用户或匹配不存在，或当前用户无权访问 |
| 429 | RATE_LIMITED | 真实服务限流，提示稍后重试 |
| 5xx | SERVICE_UNAVAILABLE | 服务异常，允许手动重试 |

## 服务端验收

1. 两个测试账号能各自登录，退出后旧凭证访问 /me 返回 401。
2. 搜索能覆盖命中、无结果及超长输入。空语音不出现播放控件。
3. A 给 B 发消息后双方拉到相同消息 ID，C 无法读取双方会话。空白消息被拒绝。
4. 匹配可返回等待、就绪和无人匹配。取消后重复查询保持取消。其他账号不能查询或取消该任务。
5. 切换到真实 API 后，客户端不应再出现自动填写验证码或本地音频。

## 边界

语音房、订单、通话、礼物、消费端钱包、支付事件、广场发布和 H5 配置均为自建方案。服务商回调格式、录音抢单、主播结算、投诉审核后台和生产计费规则仍需确认。详见[分模块约束](backend/extensions.md)。
