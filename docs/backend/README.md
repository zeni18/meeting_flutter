# 花选服务端设计与联调指南

[已经接通的核心接口和试用步骤](core-api.md) 单独列出 Flutter、React、Laravel Go 和 PostgreSQL 的联调范围。下方是全量设计。

0.3 设计覆盖 **50 张表、292 个字段、80 个外键和 91 个 HTTP 操作**。其中 14 个操作来自 Flutter 基础调用，2 个删除操作仅在 Mock 调用，75 个为服务端建议设计。未获取原版接口或数据库结构。

[按操作查表](operations.md) · [按表查字段和接口](dictionary.md) · [业务规则](extensions.md) · [高清 PNG](er.png) · [矢量图](er.svg) · [Mermaid 源文件](er.mmd)

![数据库八个业务模块实体关系图](er.png)

## 一、设计文件

| 交付物 | 使用方式 |
| --- | --- |
| [接口规范](../server-api.md) · [OpenAPI 3.0.3](../openapi.json) | 导入 Apifox 或 Postman，按 operationId 找请求、响应和错误示例 |
| [建表脚本](schema.sql) | 空库安装使用 schema.sql。已安装 0.2 的开发库仅运行 [upgrade_03.sql](upgrade_03.sql)，两者不要重复执行 |
| [核心关系](#二核心关系) · [字段级 ER 图](#字段级-er-图) | 两张图都用 Markdown 内嵌 Mermaid。唯一约束和索引以建表脚本为准 |
| [查询示例](queries.sql) · [回滚测试](smoke.sql) | 按下表的语句名查参数。所有写操作仅在开发库验证 |
| [原版界面观察](../ui-audit.md) · [接口扩展说明](extensions.md) | 含上传、已读、麦位、支付和 H5 的事务及权限规则 |

## 二、核心关系

以下两张 Mermaid 图保留 0.2 的 14 张基础表，便于老版本对照。0.3 的全部字段、索引和关系见[八个分区 ER 图](dictionary.md)。

每个方框列出英文表名和数据库中的中文表注释。沿线看向目标表，紧贴目标表的符号表示可关联的记录数。**双短线**表示恰好一条，**圆圈加短线**表示零或一条，**圆圈加三叉**表示零到多条，**短线加三叉**表示一到多条。当前外键没有要求父记录必须已有子记录。

例如，沿 `accounts` 看向 `profiles`，一个账号可以暂时没有资料，最多只有一份。反向看，每份资料必须属于一个账号。沿 `profiles` 看向 `rooms`，一个用户可以创建多个房间，每个房间只有一个房主。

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

- **关注**　`follows.follower_id` 记录谁点了关注，`target_id` 记录被关注的人。两条线分别指向同一张用户资料表。
- **房间**　`room_favorites` 和 `room_presence` 分别记录收藏和在房状态。用户可以只收藏而不在线，也可以在线但没收藏。
- **私聊**　`conversations.member_a` 和 `member_b` 是固定排序的两位成员。消息根据收发双方生成复合外键，与会话之间只有一条关系。
- **匹配**　申请人通过 `match_requests.requester_id` 发起匹配。候选记录通过 `(request_id, requester_id)` 关联任务，另有 `candidate_id` 指向入选用户。
- **短信**　`sms_challenges` 支持账号创建前验证。它使用手机号索引，没有指向账号表的数据库外键。

### 字段级 ER 图

下图列出 0.2 基础库的 80 个字段。PK 表示主键，FK 表示外键，UK 标记单列唯一约束。多个字段同时标记 PK 表示它们共同组成复合主键。

<!-- er:fields -->

```mermaid
erDiagram
    direction TB
    accounts["accounts · 用户账号"] {
        public_id id PK
        bytea phone_key UK
        timestamptz created_at
        timestamptz disabled_at
    }
    sms_challenges["sms_challenges · 短信验证码"] {
        bytea phone_key PK
        public_id challenge_id UK
        bytea code_mac
        smallint attempts
        timestamptz issued_at
        timestamptz resend_at
        timestamptz expires_at
        timestamptz consumed_at
    }
    auth_sessions["auth_sessions · 登录会话"] {
        bytea token_digest PK
        public_id user_id FK
        timestamptz issued_at
        timestamptz expires_at
        timestamptz revoked_at
    }
    profiles["profiles · 用户资料"] {
        public_id user_id PK, FK
        varchar display_name
        smallint avatar
        varchar bio
        text gender
        text role
        smallint age
        varchar city
        varchar tone
        integer coins_per_minute
        text voice_url
        boolean verified
        timestamptz last_seen_at
        integer rank_score
    }
    profile_labels["profile_labels · 用户标签与技能"] {
        public_id user_id PK, FK
        text kind PK
        varchar label PK
        smallint position
    }
    follows["follows · 用户关注关系"] {
        public_id follower_id PK, FK
        public_id target_id PK, FK
        timestamptz created_at
    }
    rooms["rooms · 语音房间"] {
        public_id id PK
        public_id owner_id FK
        varchar title
        varchar category
        smallint avatar
        integer popularity
        boolean playing
        integer rank_score
        timestamptz closed_at
    }
    room_favorites["room_favorites · 房间收藏"] {
        public_id room_id PK, FK
        public_id user_id PK, FK
        timestamptz created_at
    }
    room_presence["room_presence · 房间在线成员"] {
        public_id room_id PK, FK
        public_id user_id PK, FK
        timestamptz valid_until
    }
    moments["moments · 广场动态"] {
        public_id id PK
        public_id author_id FK
        text body
        timestamptz created_at
        timestamptz removed_at
    }
    conversations["conversations · 双人私聊会话"] {
        public_id member_a PK, FK
        public_id member_b PK, FK
        timestamptz created_at
    }
    messages["messages · 私聊消息"] {
        public_id id PK
        public_id sender_id
        public_id recipient_id
        public_id member_a FK
        public_id member_b FK
        varchar body
        timestamptz sent_at
    }
    match_requests["match_requests · 陪伴匹配任务"] {
        public_id id PK
        public_id requester_id FK
        text kind
        varchar requirement
        text status
        timestamptz created_at
        timestamptz deadline_at
        timestamptz finished_at
    }
    match_candidates["match_candidates · 匹配候选人"] {
        public_id request_id PK, FK
        public_id requester_id FK
        public_id candidate_id PK, FK
        smallint position
    }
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

<!-- /er:fields -->

完整生成与验证流程见 [工具说明](../../tool/backend/README.md)。

## 三、从接口定位到表

[全部 91 个操作](operations.md) 中包含以下基础调用。

所有受保护操作都先执行 `authenticate(token_digest)`。从结果中获取用户 ID，作为下文的 viewer。认证零行返回 401。未授权访问他人匹配任务和任务不存在统一返回 404。手机号、短信码、令牌原文不能进入日志、业务响应示例或业务表。

| Flutter 使用场景 | 操作 | queries.sql 的执行顺序 | 主要表 |
| --- | --- | --- | --- |
| 获取短信 | POST /api/v1/auth/sms | send_sms | sms_challenges |
| 验证码登录 | POST /api/v1/auth/login | lock_sms → verify_sms → login | sms_challenges、accounts、profiles、auth_sessions |
| 恢复会话 / 我的 | GET /api/v1/me | get_profile(viewer, viewer) | accounts、profiles、profile_labels |
| 退出当前设备 | DELETE /api/v1/auth/session | logout | auth_sessions |
| 陪伴列表 / 搜索 | GET /api/v1/profiles?q= | find_profiles | accounts、profiles、profile_labels |
| 对方资料 | GET /api/v1/profiles/{id} | get_profile(viewer, id) | accounts、profiles、profile_labels |
| 房间大厅 | GET /api/v1/rooms | list_rooms | rooms、room_presence、room_favorites、follows |
| 广场动态 | GET /api/v1/moments | list_moments | moments、作者资料与标签 |
| 消息列表 | GET /api/v1/conversations | list_conversations | conversations、messages、对方资料与标签 |
| 私聊历史 | GET /api/v1/conversations/{id}/messages | 校验 peer 后 list_messages | messages |
| 发文字消息 | POST /api/v1/conversations/{id}/messages | ensure_thread → send_message | conversations、messages |
| 发起匹配 | POST /api/v1/matches | publish_match | match_requests |
| 等待结果 | GET /api/v1/matches/{id} | get_match | match_requests、match_candidates、候选资料与标签 |
| 取消匹配 | DELETE /api/v1/matches/{id} | cancel_match → clear_candidates | match_requests、match_candidates |

OpenAPI 的 `x-sql-statements` 保留上述业务查询名。通用鉴权与参数校验在业务查询前执行。`finish_match` 是后台操作，不能通过用户接口直接调用。SQL 每行的 `item` 为一条 JSON 对象，应用将列表查询的结果包装成 `{"items":[]}`，单条直接返回对象。短信、登录和退出按各自响应组装，不能把数据库行原样暴露给客户端。

## 四、数据字典与组装规则

| 表 | 主键和用途 | 约束与查询重点 |
| --- | --- | --- |
| accounts | id，内部账号 | phone_key 唯一，disabled_at 非空即停用 |
| sms_challenges | phone_key，当前短信挑战 | challenge_id 唯一，attempts 限制错误次数，按 expires_at 清理 |
| auth_sessions | token_digest，每次登录创建一条 | user_id 指向账号，expires_at 与 revoked_at 控制有效性 |
| profiles | user_id，与账号一对零或一 | 可登录账号必须已建档，推荐按 rank_score 降序、user_id 升序 |
| profile_labels | user_id + kind + label | 同用户同类目 position 唯一，tag 与 skill 各自有序 |
| follows | follower_id + target_id | 有向关系，不可关注自己。反向索引支持粉丝查询 |
| rooms | id，房主为 owner_id | closed_at 为空才进入大厅，按 rank_score 降序、id 升序 |
| room_favorites | room_id + user_id | 同一用户对同一房间只能收藏一次 |
| room_presence | room_id + user_id | 心跳续期 valid_until，未到期才算在房，同一用户在同房只计一次 |
| moments | id，作者为 author_id | removed_at 为空才可见，同一时间按 id 降序 |
| conversations | member_a + member_b | 两人以固定顺序存储，反向索引覆盖用户作为第二成员的查询 |
| messages | id，sender_id 和 recipient_id 生成会话键 | 复合外键保证收发人属于同一会话，按 sent_at、id 取最新或正序拉取 |
| match_requests | id，申请人为 requester_id | 状态与完成时间联动，待处理任务按 deadline_at 建部分索引 |
| match_candidates | request_id + candidate_id | 任务与申请人复合外键，禁止自己入选，任务内 position 唯一 |

**字段对应**　公开 ID 使用 1 到 64 位 ASCII 字母、数字、下划线或连字符，由服务端产生。`profiles.user_id / display_name / voice_url / coins_per_minute` 分别映射到 `id / name / voiceUrl / coinsPerMinute`。动态与私聊的 `body` 对应 `text`。任务的 `kind` 对应 `type`。数据库时间统一使用 timestamptz，HTTP 输出 UTC。空资料文案返回空字符串，标签、技能和候选始终返回数组。头像保持现有整数编号。

**待业务确认的计算口径**　最近两分钟有心跳视为 online，注册七天内为 newcomer。当前以非空城市相同且非本人近似 nearby，不采集定位。age 是资料快照。好友暂按双向关注计算。房间人气是独立展示值，participants 是有效在房人数。favorite、friends、owned、nearby 与访问者相关，缓存不能跨用户复用。测试库可预置资料、关注、房间、动态和心跳，基础接口没有后台维护入口，扩展接口提供本人编辑、关注、发布与进房等操作。

## 五、必须保持一致的写操作

### 短信与会话

1. 应用统一手机号格式，用独立服务端密钥计算 phone_key。每次新挑战分配 challenge_id，将挑战 ID、手机号索引与验证码绑定计算 code_mac。建议两者使用不同用途密钥的 HMAC-SHA-256。账号表不保存短信正文。示例采用 60 秒重发间隔、5 分钟有效期、最多 5 次尝试。
2. `send_sms` 零行返回 429。应用负责短信供应商调用及限流。供应商明确失败时按 phone_key 和 challenge_id 一起撤销本次挑战，避免误删后发短信。真机不接受 Mock 凭证。
3. 登录在事务内通过 `lock_sms` 锁行。服务端校验 MAC 后调用 `verify_sms`，结果必须由服务端计算。失败要提交错误次数，再返回 400。成功后仅对已有且可用的账号执行 `login`，签发高熵随机令牌，仅存令牌的 SHA-256 摘要，提交后返回原令牌。未知账号的注册、资料补全流程待确认，不能凭空生成性别、年龄等资料。
4. 退出只撤销本次令牌。会话过期返回 401，客户端会清理凭据。客户端本地的最近搜索、上次匹配类型无需同步到服务端。

### 双人私聊

路径中的 id 恒为 peer 用户 ID。先校验对方存在、可访问且不是本人。以服务端登录人和 peer 作为唯一收发双方，拒绝正文中的伪造 senderId。按客户端规则 trim 和校验长度，再在同一事务创建或复用会话、插入消息。会话不单独存最后一条消息，避免两人同时发言时摘要覆盖。升级时按原发送时间和 ID 分配 seq，后续同一会话内串行写入，按 seq 查询。可见消息排除本人隐藏记录。旧文字请求不带 clientId，生产重试须提交稳定 clientId。

### 匹配与取消

- 发布写入 waiting 并设置截止时间。建议后台按在线、服务类型和可接单状态生成有序候选，调用 `finish_match`。演示超时 30 秒，定时任务须扫描已过期的 waiting 行并传空候选。查询不会触发结算。
- `finish_match` 只允许 waiting 转 ready，状态更新与写入候选在同一条 SQL 内完成。候选去重后按最早位置排序。截止时间到达后不再接纳迟到候选。
- 取消在同一个 READ COMMITTED 事务中依次执行 `cancel_match` 和 `clear_candidates`。第一条返回零行则回滚并返回 404。重复取消返回成功。如果后台先提交，取消会清空候选。如果取消先提交，后台更新匹配不到 waiting 行。
- 客户端仅在 waiting 时轮询。ready 可为空列表，cancelled 不返回旧候选。退出页面只停止轮询，不自动取消。

## 六、空库验证

目标 PostgreSQL 16+。在独立开发库中使用同一个 psql 连接，从项目根目录运行。脚本不会删除已有 schema。重复验证时改用另一个空库，或在已建表的库中仅重新加载查询文件与测试文件。

```sh
psql -X -v ON_ERROR_STOP=1 -d huaxuan_dev -f docs/backend/schema.sql -f docs/backend/queries.sql -f docs/backend/smoke.sql -f docs/backend/extensions_smoke.sql
```

已安装旧版时将首个脚本替换为 `docs/backend/upgrade_03.sql`。升级会为历史消息编号并为已有资料创建零余额钱包，须先备份和评估锁表时间。`schema.sql` 持久化表。查询文件设置当前连接的 search_path 与 UTC，临时视图和预处理语句随连接退出而释放。测试写入全部回滚，末行应为 ROLLBACK。生产服务要通过服务端参数绑定执行等价查询，不能把客户端提供的字符串作为 SQL 执行。

测试覆盖短信冷却和一次性校验、令牌撤销、搜索排除本人、房间随访问者变化、过期成员与重复入房、动态作者、双方共用同一会话、第三人隔离、空消息拒绝、候选去重、越权、取消后迟到的结果及超时空列表。扩展脚本另测跨会话游标、媒体归属、隐藏与拉黑、麦位冲突、CP 唯一性、重复入账、余额不足和订单退款。并发压测、真实供应商、后台任务调度和 HTTP 服务尚未实现。
