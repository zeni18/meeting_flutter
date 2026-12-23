# PostgreSQL 数据字典与分区 ER 图

50 张表 · 292 个字段 · 80 个外键

[01 账户、认证与匹配](#d01) · [02 用户展示与通讯录](#d02) · [03 私聊与通知](#d03) · [04 亲密关系与通话](#d04) · [05 广场与运营](#d05) · [06 语音房与麦位](#d06) · [07 充值与金币流水](#d07) · [08 礼物与收礼人](#d08)

[高清 PNG](er.png) · [矢量 SVG](er.svg) · [完整 Mermaid](er.mmd) · [接口反查](operations.md) · [建表 SQL](schema.sql)

每张图按外键所在表分组，跨组引用的父表只显示表名。PK 为主键，FK 为外键，UK 为单列唯一键。复合唯一、条件索引和检查约束见各表明细。public_id 为 1 到 64 位字母、数字、下划线或连字符。

<a id="d01"></a>

## 01 账户、认证与匹配

```mermaid
erDiagram
    direction TB
    accounts["用户账号 · accounts"] {
        public_id id PK
        bytea phone_key UK
        timestamptz created_at
        timestamptz disabled_at
    }
    sms_challenges["短信验证码 · sms_challenges"] {
        bytea phone_key PK
        public_id challenge_id UK
        bytea code_mac
        smallint attempts
        timestamptz issued_at
        timestamptz resend_at
        timestamptz expires_at
        timestamptz consumed_at
    }
    auth_sessions["登录会话 · auth_sessions"] {
        bytea token_digest PK
        public_id user_id FK
        timestamptz issued_at
        timestamptz expires_at
        timestamptz revoked_at
    }
    password_credentials["账号密码凭据 · password_credentials"] {
        public_id user_id PK, FK
        text password_hash
        timestamptz changed_at
    }
    request_keys["请求幂等记录 · request_keys"] {
        public_id user_id PK, FK
        public_id operation PK
        public_id request_id PK
        bytea body_digest
        public_id resource_id
        timestamptz created_at
    }
    profiles["用户资料 · profiles"] {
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
    match_requests["陪伴匹配任务 · match_requests"] {
        public_id id PK
        public_id requester_id FK
        text kind
        varchar requirement
        text status
        timestamptz created_at
        timestamptz deadline_at
        timestamptz finished_at
    }
    match_candidates["匹配候选人 · match_candidates"] {
        public_id request_id PK, FK
        public_id requester_id FK
        public_id candidate_id PK, FK
        smallint position
    }
    accounts ||--o{ auth_sessions : "user_id"
    accounts ||--o| profiles : "user_id"
    profiles ||--o{ match_requests : "requester_id"
    profiles ||--o{ match_candidates : "candidate_id"
    match_requests ||--o{ match_candidates : "request_id, requester_id"
    accounts ||--o| password_credentials : "user_id"
    accounts ||--o{ request_keys : "user_id"
```

<a id="db-accounts"></a>

### 用户账号 · `accounts`

`login`、`passwordLogin`、`register`、`resetPassword`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `phone_key` | bytea | 是 | UK | — |
| `created_at` | timestamptz | 是 |  | `now()` |
| `disabled_at` | timestamptz | 否 |  | — |

- `CHECK ((octet_length(phone_key) = 32))`
- `NOT NULL id`
- `NOT NULL phone_key`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `UNIQUE (phone_key)`

<a id="db-sms_challenges"></a>

### 短信验证码 · `sms_challenges`

`sendSms`、`login`、`register`、`resetPassword`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `phone_key` | bytea | 是 | PK | — |
| `challenge_id` | public_id | 是 | UK | — |
| `code_mac` | bytea | 是 |  | — |
| `attempts` | smallint | 是 |  | `0` |
| `issued_at` | timestamptz | 是 |  | `now()` |
| `resend_at` | timestamptz | 是 |  | — |
| `expires_at` | timestamptz | 是 |  | — |
| `consumed_at` | timestamptz | 否 |  | — |

- `CHECK ((octet_length(phone_key) = 32))`
- `CHECK ((octet_length(code_mac) = 32))`
- `CHECK (((attempts >= 0) AND (attempts <= 5)))`
- `CHECK (((issued_at < resend_at) AND (resend_at <= expires_at)))`
- `NOT NULL phone_key`
- `NOT NULL challenge_id`
- `NOT NULL code_mac`
- `NOT NULL attempts`
- `NOT NULL issued_at`
- `NOT NULL resend_at`
- `NOT NULL expires_at`
- `PRIMARY KEY (phone_key)`
- `UNIQUE (challenge_id)`
- `CREATE INDEX sms_expire_idx ON huaxuan.sms_challenges USING btree (expires_at)`

<a id="db-auth_sessions"></a>

### 登录会话 · `auth_sessions`

`login`、`logout`、`passwordLogin`、`register`、`resetPassword`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `token_digest` | bytea | 是 | PK | — |
| `user_id` | public_id | 是 | FK | — |
| `issued_at` | timestamptz | 是 |  | `now()` |
| `expires_at` | timestamptz | 是 |  | — |
| `revoked_at` | timestamptz | 否 |  | — |

- `CHECK ((octet_length(token_digest) = 32))`
- `CHECK ((expires_at > issued_at))`
- `NOT NULL token_digest`
- `NOT NULL user_id`
- `NOT NULL issued_at`
- `NOT NULL expires_at`
- `PRIMARY KEY (token_digest)`
- `FOREIGN KEY (user_id) REFERENCES accounts(id)`
- `CREATE INDEX session_user_idx ON huaxuan.auth_sessions USING btree (user_id, expires_at) WHERE (revoked_at IS NULL)`

<a id="db-password_credentials"></a>

### 账号密码凭据 · `password_credentials`

`passwordLogin`、`register`、`resetPassword`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `password_hash` | text | 是 |  | — |
| `changed_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((length(password_hash) >= 32))`
- `NOT NULL user_id`
- `NOT NULL password_hash`
- `NOT NULL changed_at`
- `PRIMARY KEY (user_id)`
- `FOREIGN KEY (user_id) REFERENCES accounts(id)`

<a id="db-request_keys"></a>

### 请求幂等记录 · `request_keys`

`createRoom`、`createMoment`、`report`、`invite`、`createOrder`、`orderDecision`、`startCall`、`callDecision`、`recharge`、`sendGift`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `operation` | public_id | 是 | PK | — |
| `request_id` | public_id | 是 | PK | — |
| `body_digest` | bytea | 是 |  | — |
| `resource_id` | public_id | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((octet_length(body_digest) = 32))`
- `NOT NULL user_id`
- `NOT NULL operation`
- `NOT NULL request_id`
- `NOT NULL body_digest`
- `NOT NULL resource_id`
- `NOT NULL created_at`
- `PRIMARY KEY (user_id, operation, request_id)`
- `FOREIGN KEY (user_id) REFERENCES accounts(id)`

<a id="db-profiles"></a>

### 用户资料 · `profiles`

`getMe`、`editProfile`、`findProfiles`、`getProfile`、`listMoments`、`register`、`discoverProfiles`、`contacts`、`createOrder`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `display_name` | varchar(48) | 是 |  | — |
| `avatar` | smallint | 是 |  | — |
| `bio` | varchar(500) | 是 |  | `''::character varying` |
| `gender` | text | 是 |  | — |
| `role` | text | 是 |  | — |
| `age` | smallint | 是 |  | — |
| `city` | varchar(64) | 是 |  | `''::character varying` |
| `tone` | varchar(32) | 是 |  | `''::character varying` |
| `coins_per_minute` | integer | 是 |  | `0` |
| `voice_url` | text | 是 |  | `''::text` |
| `verified` | boolean | 是 |  | `false` |
| `last_seen_at` | timestamptz | 否 |  | — |
| `rank_score` | integer | 是 |  | `0` |

- `CHECK ((btrim((display_name)::text) <> ''::text))`
- `CHECK (((avatar >= 1) AND (avatar <= 7)))`
- `CHECK ((gender = ANY (ARRAY['女生'::text, '男生'::text])))`
- `CHECK ((role = ANY (ARRAY['消费用户'::text, '陪伴师'::text])))`
- `CHECK (((age >= 0) AND (age <= 150)))`
- `CHECK ((coins_per_minute >= 0))`
- `CHECK (((voice_url = ''::text) OR (voice_url ~~ 'https://%'::text)))`
- `NOT NULL user_id`
- `NOT NULL display_name`
- `NOT NULL avatar`
- `NOT NULL bio`
- `NOT NULL gender`
- `NOT NULL role`
- `NOT NULL age`
- `NOT NULL city`
- `NOT NULL tone`
- `NOT NULL coins_per_minute`
- `NOT NULL voice_url`
- `NOT NULL verified`
- `NOT NULL rank_score`
- `PRIMARY KEY (user_id)`
- `FOREIGN KEY (user_id) REFERENCES accounts(id)`
- `CREATE INDEX profiles_rank_idx ON huaxuan.profiles USING btree (rank_score DESC, user_id)`

<a id="db-match_requests"></a>

### 陪伴匹配任务 · `match_requests`

`publishMatch`、`getMatch`、`cancelMatch`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `requester_id` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `requirement` | varchar(100) | 是 |  | `''::character varying` |
| `status` | text | 是 |  | `'waiting'::text` |
| `created_at` | timestamptz | 是 |  | `now()` |
| `deadline_at` | timestamptz | 是 |  | — |
| `finished_at` | timestamptz | 否 |  | — |

- `CHECK ((kind = ANY (ARRAY['聊天'::text, '听歌'::text])))`
- `CHECK ((status = ANY (ARRAY['waiting'::text, 'ready'::text, 'cancelled'::text])))`
- `CHECK ((deadline_at > created_at))`
- `CHECK (((status = 'waiting'::text) = (finished_at IS NULL)))`
- `NOT NULL id`
- `NOT NULL requester_id`
- `NOT NULL kind`
- `NOT NULL requirement`
- `NOT NULL status`
- `NOT NULL created_at`
- `NOT NULL deadline_at`
- `PRIMARY KEY (id)`
- `UNIQUE (id, requester_id)`
- `FOREIGN KEY (requester_id) REFERENCES profiles(user_id)`
- `CREATE INDEX match_due_idx ON huaxuan.match_requests USING btree (deadline_at) WHERE (status = 'waiting'::text)`
- `CREATE INDEX match_owner_idx ON huaxuan.match_requests USING btree (requester_id, created_at DESC)`

<a id="db-match_candidates"></a>

### 匹配候选人 · `match_candidates`

`getMatch`、`cancelMatch`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `request_id` | public_id | 是 | PK, FK | — |
| `requester_id` | public_id | 是 | FK | — |
| `candidate_id` | public_id | 是 | PK, FK | — |
| `position` | smallint | 是 |  | — |

- `CHECK (("position" >= 0))`
- `CHECK (((candidate_id)::text <> (requester_id)::text))`
- `NOT NULL request_id`
- `NOT NULL requester_id`
- `NOT NULL candidate_id`
- `NOT NULL "position"`
- `PRIMARY KEY (request_id, candidate_id)`
- `UNIQUE (request_id, "position")`
- `FOREIGN KEY (candidate_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (request_id, requester_id) REFERENCES match_requests(id, requester_id) ON DELETE CASCADE`
- `CREATE INDEX candidates_user_idx ON huaxuan.match_candidates USING btree (candidate_id)`

<a id="d02"></a>

## 02 用户展示与通讯录

```mermaid
erDiagram
    direction TB
    profile_labels["用户标签与技能 · profile_labels"] {
        public_id user_id PK, FK
        text kind PK
        varchar label PK
        smallint position
    }
    follows["用户关注关系 · follows"] {
        public_id follower_id PK, FK
        public_id target_id PK, FK
        timestamptz created_at
    }
    profile_badges["头像框与徽章 · profile_badges"] {
        public_id user_id PK, FK
        public_id badge_key PK
        text kind
        varchar label
        text image_url
        timestamptz expires_at
    }
    media_assets["上传媒体 · media_assets"] {
        public_id id PK
        public_id owner_id FK
        text kind
        text purpose
        text object_key UK
        text mime
        bigint bytes
        integer duration_ms
        text status
        timestamptz created_at
    }
    profile_media["主页媒体 · profile_media"] {
        public_id user_id PK, FK
        text slot PK
        smallint position PK
        public_id media_id FK
    }
    contact_settings["备注及黑名单 · contact_settings"] {
        public_id user_id PK, FK
        public_id peer_id PK, FK
        varchar alias
        varchar description
        public_id photo_id FK
        boolean blocked
    }
    quick_replies["快捷回复 · quick_replies"] {
        public_id id PK
        public_id user_id FK
        varchar body
        public_id voice_id FK
        timestamptz created_at
    }
    reports["用户举报 · reports"] {
        public_id id PK
        public_id reporter_id FK
        public_id target_id FK
        varchar reason
        varchar description
        public_id evidence_id FK
        text status
        timestamptz created_at
    }
    profiles ||--o{ profile_labels : "user_id"
    profiles ||--o{ follows : "follower_id"
    profiles ||--o{ follows : "target_id"
    profiles ||--o{ media_assets : "owner_id"
    profiles ||--o{ profile_media : "user_id"
    media_assets ||--o{ profile_media : "user_id, media_id"
    profiles ||--o{ profile_badges : "user_id"
    profiles ||--o{ contact_settings : "user_id"
    profiles ||--o{ contact_settings : "peer_id"
    media_assets |o--o{ contact_settings : "user_id, photo_id"
    profiles ||--o{ quick_replies : "user_id"
    media_assets |o--o{ quick_replies : "user_id, voice_id"
    profiles ||--o{ reports : "reporter_id"
    profiles ||--o{ reports : "target_id"
    media_assets |o--o{ reports : "reporter_id, evidence_id"
```

<a id="db-profile_labels"></a>

### 用户标签与技能 · `profile_labels`

`getMe`、`editProfile`、`findProfiles`、`getProfile`、`discoverProfiles`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `kind` | text | 是 | PK | — |
| `label` | varchar(40) | 是 | PK | — |
| `position` | smallint | 是 |  | — |

- `CHECK ((kind = ANY (ARRAY['tag'::text, 'skill'::text])))`
- `CHECK ((btrim((label)::text) <> ''::text))`
- `CHECK (("position" >= 0))`
- `NOT NULL user_id`
- `NOT NULL kind`
- `NOT NULL label`
- `NOT NULL "position"`
- `PRIMARY KEY (user_id, kind, label)`
- `UNIQUE (user_id, kind, "position")`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id) ON DELETE CASCADE`
- `CREATE INDEX labels_search_idx ON huaxuan.profile_labels USING btree (kind, label, user_id)`

<a id="db-follows"></a>

### 用户关注关系 · `follows`

`listRooms`、`follow`、`unfollow`、`contacts`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `follower_id` | public_id | 是 | PK, FK | — |
| `target_id` | public_id | 是 | PK, FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK (((follower_id)::text <> (target_id)::text))`
- `NOT NULL follower_id`
- `NOT NULL target_id`
- `NOT NULL created_at`
- `PRIMARY KEY (follower_id, target_id)`
- `FOREIGN KEY (follower_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (target_id) REFERENCES profiles(user_id)`
- `CREATE INDEX follows_reverse_idx ON huaxuan.follows USING btree (target_id, follower_id)`

<a id="db-profile_badges"></a>

### 头像框与徽章 · `profile_badges`

`showcase`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `badge_key` | public_id | 是 | PK | — |
| `kind` | text | 是 |  | — |
| `label` | varchar(40) | 是 |  | — |
| `image_url` | text | 是 |  | — |
| `expires_at` | timestamptz | 否 |  | — |

- `CHECK ((kind = ANY (ARRAY['frame'::text, 'badge'::text, 'title'::text])))`
- `CHECK ((image_url ~~ 'https://%'::text))`
- `NOT NULL user_id`
- `NOT NULL badge_key`
- `NOT NULL kind`
- `NOT NULL label`
- `NOT NULL image_url`
- `PRIMARY KEY (user_id, badge_key)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`

<a id="db-media_assets"></a>

### 上传媒体 · `media_assets`

`createMoment`、`sendMessage`、`listMessages`、`prepareUpload`、`completeUpload`、`getMedia`、`showcase`、`updateShowcase`、`setNote`、`report`、`createReply`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `owner_id` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `purpose` | text | 是 |  | — |
| `object_key` | text | 是 | UK | — |
| `mime` | text | 是 |  | — |
| `bytes` | bigint | 是 |  | — |
| `duration_ms` | integer | 否 |  | — |
| `status` | text | 是 |  | `'pending'::text` |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((kind = ANY (ARRAY['image'::text, 'voice'::text, 'video'::text])))`
- `CHECK ((purpose = ANY (ARRAY['chat'::text, 'profile'::text, 'note'::text, 'report'::text, 'moment'::text, 'reply'::text])))`
- `CHECK (((bytes >= 1) AND (bytes <= 104857600)))`
- `CHECK (((duration_ms >= 1) AND (duration_ms <= 86400000)))`
- `CHECK ((status = ANY (ARRAY['pending'::text, 'ready'::text, 'rejected'::text, 'expired'::text])))`
- `CHECK (((status <> 'ready'::text) OR (kind = 'image'::text) OR (duration_ms IS NOT NULL)))`
- `CHECK (((purpose <> ALL (ARRAY['chat'::text, 'reply'::text])) OR (kind = 'image'::text) OR ((kind = 'voice'::text) AND (duration_ms <= 60000))))`
- `NOT NULL id`
- `NOT NULL owner_id`
- `NOT NULL kind`
- `NOT NULL purpose`
- `NOT NULL object_key`
- `NOT NULL mime`
- `NOT NULL bytes`
- `NOT NULL status`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `UNIQUE (object_key)`
- `UNIQUE (owner_id, id)`
- `UNIQUE (owner_id, id, kind)`
- `FOREIGN KEY (owner_id) REFERENCES profiles(user_id)`
- `CREATE INDEX media_owner_idx ON huaxuan.media_assets USING btree (owner_id, purpose, created_at DESC)`

<a id="db-profile_media"></a>

### 主页媒体 · `profile_media`

`getMedia`、`showcase`、`updateShowcase`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `slot` | text | 是 | PK | — |
| `position` | smallint | 是 | PK | — |
| `media_id` | public_id | 是 | FK | — |

- `CHECK ((slot = ANY (ARRAY['avatar'::text, 'album'::text, 'voice'::text])))`
- `CHECK (((("position" >= 0) AND ("position" <= 8)) AND ((slot = 'album'::text) OR ("position" = 0))))`
- `NOT NULL user_id`
- `NOT NULL slot`
- `NOT NULL "position"`
- `NOT NULL media_id`
- `PRIMARY KEY (user_id, slot, "position")`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (user_id, media_id) REFERENCES media_assets(owner_id, id)`

<a id="db-contact_settings"></a>

### 备注及黑名单 · `contact_settings`

`sendMessage`、`listConversations`、`contacts`、`getContact`、`setNote`、`block`、`invite`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `peer_id` | public_id | 是 | PK, FK | — |
| `alias` | varchar(20) | 是 |  | `''::character varying` |
| `description` | varchar(200) | 是 |  | `''::character varying` |
| `photo_id` | public_id | 否 | FK | — |
| `blocked` | boolean | 是 |  | `false` |

- `CHECK (((user_id)::text <> (peer_id)::text))`
- `NOT NULL user_id`
- `NOT NULL peer_id`
- `NOT NULL alias`
- `NOT NULL description`
- `NOT NULL blocked`
- `PRIMARY KEY (user_id, peer_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (peer_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (user_id, photo_id) REFERENCES media_assets(owner_id, id)`
- `CREATE INDEX blocked_peer_idx ON huaxuan.contact_settings USING btree (peer_id, user_id) WHERE blocked`

<a id="db-quick_replies"></a>

### 快捷回复 · `quick_replies`

`listReplies`、`createReply`、`deleteReply`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `user_id` | public_id | 是 | FK | — |
| `body` | varchar(60) | 否 |  | — |
| `voice_id` | public_id | 否 | FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK (((num_nonnulls(body, voice_id) = 1) AND ((body IS NULL) OR (btrim((body)::text) <> ''::text))))`
- `NOT NULL id`
- `NOT NULL user_id`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (user_id, voice_id) REFERENCES media_assets(owner_id, id)`
- `CREATE INDEX replies_owner_idx ON huaxuan.quick_replies USING btree (user_id, created_at)`

<a id="db-reports"></a>

### 用户举报 · `reports`

`report`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `reporter_id` | public_id | 是 | FK | — |
| `target_id` | public_id | 是 | FK | — |
| `reason` | varchar(40) | 是 |  | — |
| `description` | varchar(500) | 是 |  | — |
| `evidence_id` | public_id | 否 | FK | — |
| `status` | text | 是 |  | `'pending'::text` |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((length(btrim((description)::text)) >= 10))`
- `CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'dismissed'::text])))`
- `CHECK (((reporter_id)::text <> (target_id)::text))`
- `NOT NULL id`
- `NOT NULL reporter_id`
- `NOT NULL target_id`
- `NOT NULL reason`
- `NOT NULL description`
- `NOT NULL status`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (reporter_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (target_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (reporter_id, evidence_id) REFERENCES media_assets(owner_id, id)`
- `CREATE INDEX reports_queue_idx ON huaxuan.reports USING btree (status, created_at)`

<a id="d03"></a>

## 03 私聊与通知

```mermaid
erDiagram
    direction TB
    conversations["双人私聊会话 · conversations"] {
        public_id member_a PK, FK
        public_id member_b PK, FK
        timestamptz created_at
    }
    messages["私聊消息 · messages"] {
        public_id id PK
        public_id sender_id FK
        public_id recipient_id
        public_id member_a FK
        public_id member_b FK
        varchar body
        timestamptz sent_at
        text kind FK
        public_id media_id FK
        public_id client_id
        bigint seq UK
    }
    conversation_state["会话偏好与已读游标 · conversation_state"] {
        public_id member_a PK, FK
        public_id member_b PK, FK
        public_id user_id PK, FK
        public_id read_id FK
        public_id hidden_through FK
        timestamptz pinned_at
    }
    hidden_messages["个人隐藏消息 · hidden_messages"] {
        public_id member_a FK
        public_id member_b FK
        public_id message_id PK, FK
        public_id user_id PK, FK
        timestamptz hidden_at
    }
    notifications["站内通知 · notifications"] {
        public_id id PK
        public_id user_id FK
        text channel
        varchar body
        timestamptz created_at
        timestamptz read_at
        timestamptz hidden_at
    }
    notification_preferences["通知开关 · notification_preferences"] {
        public_id user_id PK, FK
        boolean enabled
        boolean gift
        boolean constellation
        boolean invitation
        boolean effects
        boolean sound
        boolean vibrate
    }
    profiles ||--o{ conversations : "member_a"
    profiles ||--o{ conversations : "member_b"
    conversations |o--o{ messages : "member_a, member_b"
    media_assets |o--o{ messages : "sender_id, media_id, kind"
    profiles ||--o{ conversation_state : "user_id"
    conversations ||--o{ conversation_state : "member_a, member_b"
    messages |o--o{ conversation_state : "member_a, member_b, read_id"
    messages |o--o{ conversation_state : "member_a, member_b, hidden_through"
    profiles ||--o{ hidden_messages : "user_id"
    messages ||--o{ hidden_messages : "member_a, member_b, message_id"
    profiles ||--o| notification_preferences : "user_id"
    profiles ||--o{ notifications : "user_id"
```

<a id="db-conversations"></a>

### 双人私聊会话 · `conversations`

`sendMessage`、`listConversations`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `member_a` | public_id | 是 | PK, FK | — |
| `member_b` | public_id | 是 | PK, FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK (((member_a)::text < (member_b)::text))`
- `NOT NULL member_a`
- `NOT NULL member_b`
- `NOT NULL created_at`
- `PRIMARY KEY (member_a, member_b)`
- `FOREIGN KEY (member_a) REFERENCES profiles(user_id)`
- `FOREIGN KEY (member_b) REFERENCES profiles(user_id)`
- `CREATE INDEX conversations_b_idx ON huaxuan.conversations USING btree (member_b, member_a)`

<a id="db-messages"></a>

### 私聊消息 · `messages`

`sendMessage`、`listMessages`、`listConversations`、`hideThreads`、`getMedia`、`markRead`、`hideMessage`、`searchThread`、`getUnread`、`clearUnread`、`getIntimacy`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `sender_id` | public_id | 是 | FK | — |
| `recipient_id` | public_id | 是 |  | — |
| `member_a` | public_id | 否 | FK | `LEAST(sender_id, recipient_id)` |
| `member_b` | public_id | 否 | FK | `GREATEST(sender_id, recipient_id)` |
| `body` | varchar(500) | 是 |  | — |
| `sent_at` | timestamptz | 是 |  | `clock_timestamp()` |
| `kind` | text | 是 | FK | `'text'::text` |
| `media_id` | public_id | 否 | FK | — |
| `client_id` | public_id | 否 |  | — |
| `seq` | bigint | 是 | UK | IDENTITY |

- `CHECK (((body)::text ~ '[^[:space:]]'::text))`
- `NOT NULL id`
- `NOT NULL sender_id`
- `NOT NULL recipient_id`
- `NOT NULL body`
- `NOT NULL sent_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (member_a, member_b) REFERENCES conversations(member_a, member_b)`
- `NOT NULL kind`
- `UNIQUE (sender_id, client_id)`
- `UNIQUE (member_a, member_b, id)`
- `UNIQUE (seq)`
- `CHECK ((kind = ANY (ARRAY['text'::text, 'image'::text, 'voice'::text])))`
- `CHECK (((kind = 'text'::text) = (media_id IS NULL)))`
- `FOREIGN KEY (sender_id, media_id, kind) REFERENCES media_assets(owner_id, id, kind)`
- `NOT NULL seq`
- `CREATE INDEX messages_history_idx ON huaxuan.messages USING btree (member_a, member_b, sent_at DESC, id DESC)`
- `CREATE INDEX messages_order_idx ON huaxuan.messages USING btree (member_a, member_b, seq DESC)`
- `CREATE INDEX messages_unread_idx ON huaxuan.messages USING btree (recipient_id, sender_id, seq)`

<a id="db-conversation_state"></a>

### 会话偏好与已读游标 · `conversation_state`

`listMessages`、`listConversations`、`hideThreads`、`markRead`、`pinThread`、`searchThread`、`getUnread`、`clearUnread`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `member_a` | public_id | 是 | PK, FK | — |
| `member_b` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |
| `read_id` | public_id | 否 | FK | — |
| `hidden_through` | public_id | 否 | FK | — |
| `pinned_at` | timestamptz | 否 |  | — |

- `CHECK ((((user_id)::text = (member_a)::text) OR ((user_id)::text = (member_b)::text)))`
- `NOT NULL member_a`
- `NOT NULL member_b`
- `NOT NULL user_id`
- `PRIMARY KEY (member_a, member_b, user_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (member_a, member_b) REFERENCES conversations(member_a, member_b)`
- `FOREIGN KEY (member_a, member_b, read_id) REFERENCES messages(member_a, member_b, id)`
- `FOREIGN KEY (member_a, member_b, hidden_through) REFERENCES messages(member_a, member_b, id)`
- `CREATE INDEX pinned_idx ON huaxuan.conversation_state USING btree (user_id, pinned_at DESC) WHERE (pinned_at IS NOT NULL)`

<a id="db-hidden_messages"></a>

### 个人隐藏消息 · `hidden_messages`

`listMessages`、`listConversations`、`hideMessage`、`searchThread`、`getUnread`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `member_a` | public_id | 是 | FK | — |
| `member_b` | public_id | 是 | FK | — |
| `message_id` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |
| `hidden_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((((user_id)::text = (member_a)::text) OR ((user_id)::text = (member_b)::text)))`
- `NOT NULL member_a`
- `NOT NULL member_b`
- `NOT NULL message_id`
- `NOT NULL user_id`
- `NOT NULL hidden_at`
- `PRIMARY KEY (user_id, message_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (member_a, member_b, message_id) REFERENCES messages(member_a, member_b, id)`

<a id="db-notifications"></a>

### 站内通知 · `notifications`

`getUnread`、`clearUnread`、`listNotifications`、`readNotices`、`hideNotice`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `user_id` | public_id | 是 | FK | — |
| `channel` | text | 是 |  | — |
| `body` | varchar(500) | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |
| `read_at` | timestamptz | 否 |  | — |
| `hidden_at` | timestamptz | 否 |  | — |

- `CHECK ((channel = ANY (ARRAY['system'::text, 'square'::text])))`
- `NOT NULL id`
- `NOT NULL user_id`
- `NOT NULL channel`
- `NOT NULL body`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `CREATE INDEX notice_inbox_idx ON huaxuan.notifications USING btree (user_id, channel, created_at DESC, id DESC) WHERE (hidden_at IS NULL)`

<a id="db-notification_preferences"></a>

### 通知开关 · `notification_preferences`

`getSettings`、`updateSettings`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `enabled` | boolean | 是 |  | `false` |
| `gift` | boolean | 是 |  | `false` |
| `constellation` | boolean | 是 |  | `false` |
| `invitation` | boolean | 是 |  | `false` |
| `effects` | boolean | 是 |  | `false` |
| `sound` | boolean | 是 |  | `false` |
| `vibrate` | boolean | 是 |  | `false` |

- `NOT NULL user_id`
- `NOT NULL enabled`
- `NOT NULL gift`
- `NOT NULL constellation`
- `NOT NULL invitation`
- `NOT NULL effects`
- `NOT NULL sound`
- `NOT NULL vibrate`
- `PRIMARY KEY (user_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`

<a id="d04"></a>

## 04 亲密关系与通话

```mermaid
erDiagram
    direction TB
    relationship_requests["关系申请 · relationship_requests"] {
        public_id id PK
        public_id sender_id FK
        public_id peer_id FK
        text kind
        text state
        timestamptz created_at
        timestamptz expires_at
    }
    relationships["亲密关系 · relationships"] {
        public_id id PK, FK
        public_id member_a FK
        public_id member_b FK
        text kind
        timestamptz started_at
        timestamptz ended_at
    }
    cp_members["挚爱唯一席位 · cp_members"] {
        public_id user_id PK, FK
        public_id relationship_id FK
    }
    intimacy_events["陪伴值明细 · intimacy_events"] {
        text source PK
        public_id event_id PK
        public_id member_a PK, FK
        public_id member_b PK, FK
        bigint points
        timestamptz occurred_at
    }
    service_orders["服务订单 · service_orders"] {
        public_id id PK
        public_id buyer_id FK
        public_id seller_id FK
        varchar service
        integer rate
        integer max_minutes
        text status
        bigint charged
        timestamptz created_at
    }
    calls["语音通话 · calls"] {
        public_id id PK
        public_id order_id UK, FK
        public_id channel UK
        text state
        timestamptz started_at
        timestamptz ended_at
    }
    profiles ||--o{ relationship_requests : "sender_id"
    profiles ||--o{ relationship_requests : "peer_id"
    relationship_requests ||--o| relationships : "id"
    profiles ||--o{ relationships : "member_a"
    profiles ||--o{ relationships : "member_b"
    profiles ||--o| cp_members : "user_id"
    relationships ||--o{ cp_members : "relationship_id"
    profiles ||--o{ intimacy_events : "member_a"
    profiles ||--o{ intimacy_events : "member_b"
    profiles ||--o{ service_orders : "buyer_id"
    profiles ||--o{ service_orders : "seller_id"
    service_orders ||--o| calls : "order_id"
```

<a id="db-relationship_requests"></a>

### 关系申请 · `relationship_requests`

`listRequests`、`invite`、`decideInvite`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `sender_id` | public_id | 是 | FK | — |
| `peer_id` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `state` | text | 是 |  | `'pending'::text` |
| `created_at` | timestamptz | 是 |  | `now()` |
| `expires_at` | timestamptz | 是 |  | `(now() + '24:00:00'::interval)` |

- `CHECK ((kind = ANY (ARRAY['friend'::text, 'close'::text, 'cp'::text])))`
- `CHECK ((state = ANY (ARRAY['pending'::text, 'accepted'::text, 'rejected'::text, 'expired'::text, 'cancelled'::text])))`
- `CHECK ((((sender_id)::text <> (peer_id)::text) AND (expires_at > created_at)))`
- `NOT NULL id`
- `NOT NULL sender_id`
- `NOT NULL peer_id`
- `NOT NULL kind`
- `NOT NULL state`
- `NOT NULL created_at`
- `NOT NULL expires_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (sender_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (peer_id) REFERENCES profiles(user_id)`
- `CREATE INDEX invite_peer_idx ON huaxuan.relationship_requests USING btree (peer_id, state, created_at DESC)`
- `CREATE UNIQUE INDEX one_invite_idx ON huaxuan.relationship_requests USING btree (LEAST(sender_id, peer_id), GREATEST(sender_id, peer_id)) WHERE (state = 'pending'::text)`

<a id="db-relationships"></a>

### 亲密关系 · `relationships`

`contacts`、`decideInvite`、`endRelation`、`getIntimacy`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK, FK | — |
| `member_a` | public_id | 是 | FK | — |
| `member_b` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `started_at` | timestamptz | 是 |  | `now()` |
| `ended_at` | timestamptz | 否 |  | — |

- `CHECK ((kind = ANY (ARRAY['friend'::text, 'close'::text, 'cp'::text])))`
- `CHECK ((((member_a)::text < (member_b)::text) AND ((ended_at IS NULL) OR (ended_at >= started_at))))`
- `NOT NULL id`
- `NOT NULL member_a`
- `NOT NULL member_b`
- `NOT NULL kind`
- `NOT NULL started_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (id) REFERENCES relationship_requests(id)`
- `FOREIGN KEY (member_a) REFERENCES profiles(user_id)`
- `FOREIGN KEY (member_b) REFERENCES profiles(user_id)`
- `CREATE UNIQUE INDEX one_relation_idx ON huaxuan.relationships USING btree (member_a, member_b) WHERE (ended_at IS NULL)`

<a id="db-cp_members"></a>

### 挚爱唯一席位 · `cp_members`

`decideInvite`、`endRelation`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `relationship_id` | public_id | 是 | FK | — |

- `NOT NULL user_id`
- `NOT NULL relationship_id`
- `PRIMARY KEY (user_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (relationship_id) REFERENCES relationships(id) ON DELETE CASCADE`

<a id="db-intimacy_events"></a>

### 陪伴值明细 · `intimacy_events`

`getIntimacy`、`intimacyHistory`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `source` | text | 是 | PK | — |
| `event_id` | public_id | 是 | PK | — |
| `member_a` | public_id | 是 | PK, FK | — |
| `member_b` | public_id | 是 | PK, FK | — |
| `points` | bigint | 是 |  | — |
| `occurred_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((source = ANY (ARRAY['message'::text, 'call'::text, 'seat'::text, 'gift'::text])))`
- `CHECK ((points > 0))`
- `CHECK (((member_a)::text < (member_b)::text))`
- `NOT NULL source`
- `NOT NULL event_id`
- `NOT NULL member_a`
- `NOT NULL member_b`
- `NOT NULL points`
- `NOT NULL occurred_at`
- `PRIMARY KEY (source, event_id, member_a, member_b)`
- `FOREIGN KEY (member_a) REFERENCES profiles(user_id)`
- `FOREIGN KEY (member_b) REFERENCES profiles(user_id)`
- `CREATE INDEX intimacy_recent_idx ON huaxuan.intimacy_events USING btree (member_a, member_b, occurred_at DESC)`

<a id="db-service_orders"></a>

### 服务订单 · `service_orders`

`createOrder`、`orders`、`order`、`orderDecision`、`startCall`、`getCall`、`callDecision`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `buyer_id` | public_id | 是 | FK | — |
| `seller_id` | public_id | 是 | FK | — |
| `service` | varchar(40) | 是 |  | — |
| `rate` | integer | 是 |  | — |
| `max_minutes` | integer | 是 |  | — |
| `status` | text | 是 |  | — |
| `charged` | bigint | 是 |  | `0` |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((rate >= 0))`
- `CHECK (((max_minutes >= 1) AND (max_minutes <= 180)))`
- `CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'active'::text, 'completed'::text, 'cancelled'::text, 'refunded'::text])))`
- `CHECK (((charged >= 0) AND (charged <= ((rate)::bigint * max_minutes))))`
- `CHECK (((buyer_id)::text <> (seller_id)::text))`
- `NOT NULL id`
- `NOT NULL buyer_id`
- `NOT NULL seller_id`
- `NOT NULL service`
- `NOT NULL rate`
- `NOT NULL max_minutes`
- `NOT NULL status`
- `NOT NULL charged`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (buyer_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (seller_id) REFERENCES profiles(user_id)`
- `CREATE INDEX order_buyer_idx ON huaxuan.service_orders USING btree (buyer_id, created_at DESC)`
- `CREATE INDEX order_seller_idx ON huaxuan.service_orders USING btree (seller_id, created_at DESC)`

<a id="db-calls"></a>

### 语音通话 · `calls`

`startCall`、`getCall`、`callDecision`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `order_id` | public_id | 是 | UK, FK | — |
| `channel` | public_id | 是 | UK | — |
| `state` | text | 是 |  | — |
| `started_at` | timestamptz | 否 |  | — |
| `ended_at` | timestamptz | 否 |  | — |

- `CHECK ((state = ANY (ARRAY['ringing'::text, 'connected'::text, 'ended'::text, 'declined'::text, 'timeout'::text])))`
- `CHECK (((state <> ALL (ARRAY['connected'::text, 'ended'::text])) OR (started_at IS NOT NULL)))`
- `CHECK (((state = ANY (ARRAY['ended'::text, 'declined'::text, 'timeout'::text])) = (ended_at IS NOT NULL)))`
- `CHECK ((ended_at >= started_at))`
- `NOT NULL id`
- `NOT NULL order_id`
- `NOT NULL channel`
- `NOT NULL state`
- `PRIMARY KEY (id)`
- `UNIQUE (order_id)`
- `UNIQUE (channel)`
- `FOREIGN KEY (order_id) REFERENCES service_orders(id)`

<a id="d05"></a>

## 05 广场与运营

```mermaid
erDiagram
    direction TB
    moments["广场动态 · moments"] {
        public_id id PK
        public_id author_id FK
        text body
        timestamptz created_at
        timestamptz removed_at
        text moderation
    }
    moment_media["动态附件 · moment_media"] {
        public_id moment_id PK, FK
        public_id author_id FK
        smallint position PK
        public_id media_id FK
    }
    topics["广场话题 · topics"] {
        public_id id PK
        varchar name UK
        integer position
    }
    moment_topics["动态话题 · moment_topics"] {
        public_id moment_id PK, FK
        public_id topic_id PK, FK
    }
    moment_likes["动态点赞 · moment_likes"] {
        public_id moment_id PK, FK
        public_id user_id PK, FK
        timestamptz created_at
    }
    featured_moments["精选动态 · featured_moments"] {
        public_id moment_id PK, FK
        timestamptz starts_at
        timestamptz ends_at
        integer priority
    }
    web_pages["H5页面配置 · web_pages"] {
        public_id slug PK
        varchar title
        text url
        text presentation
        integer revision
        boolean enabled
    }
    placements["运营推荐位 · placements"] {
        public_id id PK
        public_id slot
        varchar title
        text image_url
        public_id page_slug FK
        public_id room_id FK
        smallint position
        timestamptz starts_at
        timestamptz ends_at
    }
    profiles ||--o{ moments : "author_id"
    moments ||--o{ moment_media : "moment_id, author_id"
    media_assets ||--o{ moment_media : "author_id, media_id"
    moments ||--o{ moment_topics : "moment_id"
    topics ||--o{ moment_topics : "topic_id"
    moments ||--o{ moment_likes : "moment_id"
    profiles ||--o{ moment_likes : "user_id"
    moments ||--o| featured_moments : "moment_id"
    web_pages |o--o{ placements : "page_slug"
    rooms |o--o{ placements : "room_id"
```

<a id="db-moments"></a>

### 广场动态 · `moments`

`listMoments`、`createMoment`、`likeMoment`、`unlikeMoment`、`removeMoment`、`highlights`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `author_id` | public_id | 是 | FK | — |
| `body` | text | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |
| `removed_at` | timestamptz | 否 |  | — |
| `moderation` | text | 是 |  | `'pending'::text` |

- `CHECK ((btrim(body) <> ''::text))`
- `NOT NULL id`
- `NOT NULL author_id`
- `NOT NULL body`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (author_id) REFERENCES profiles(user_id)`
- `NOT NULL moderation`
- `UNIQUE (id, author_id)`
- `CHECK ((moderation = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text])))`
- `CREATE INDEX moments_author_idx ON huaxuan.moments USING btree (author_id, created_at DESC)`
- `CREATE INDEX moments_feed_idx ON huaxuan.moments USING btree (created_at DESC, id DESC) WHERE (removed_at IS NULL)`

<a id="db-moment_media"></a>

### 动态附件 · `moment_media`

`listMoments`、`createMoment`、`getMedia`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `moment_id` | public_id | 是 | PK, FK | — |
| `author_id` | public_id | 是 | FK | — |
| `position` | smallint | 是 | PK | — |
| `media_id` | public_id | 是 | FK | — |

- `CHECK ((("position" >= 0) AND ("position" <= 8)))`
- `NOT NULL moment_id`
- `NOT NULL author_id`
- `NOT NULL "position"`
- `NOT NULL media_id`
- `PRIMARY KEY (moment_id, "position")`
- `FOREIGN KEY (moment_id, author_id) REFERENCES moments(id, author_id)`
- `FOREIGN KEY (author_id, media_id) REFERENCES media_assets(owner_id, id)`

<a id="db-topics"></a>

### 广场话题 · `topics`

`highlights`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `name` | varchar(40) | 是 | UK | — |
| `position` | integer | 是 |  | `0` |

- `NOT NULL id`
- `NOT NULL name`
- `NOT NULL "position"`
- `PRIMARY KEY (id)`
- `UNIQUE (name)`

<a id="db-moment_topics"></a>

### 动态话题 · `moment_topics`

`listMoments`、`createMoment`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `moment_id` | public_id | 是 | PK, FK | — |
| `topic_id` | public_id | 是 | PK, FK | — |

- `NOT NULL moment_id`
- `NOT NULL topic_id`
- `PRIMARY KEY (moment_id, topic_id)`
- `FOREIGN KEY (moment_id) REFERENCES moments(id)`
- `FOREIGN KEY (topic_id) REFERENCES topics(id)`
- `CREATE INDEX topic_posts_idx ON huaxuan.moment_topics USING btree (topic_id, moment_id)`

<a id="db-moment_likes"></a>

### 动态点赞 · `moment_likes`

`listMoments`、`likeMoment`、`unlikeMoment`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `moment_id` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `NOT NULL moment_id`
- `NOT NULL user_id`
- `NOT NULL created_at`
- `PRIMARY KEY (moment_id, user_id)`
- `FOREIGN KEY (moment_id) REFERENCES moments(id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`

<a id="db-featured_moments"></a>

### 精选动态 · `featured_moments`

`highlights`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `moment_id` | public_id | 是 | PK, FK | — |
| `starts_at` | timestamptz | 是 |  | — |
| `ends_at` | timestamptz | 是 |  | — |
| `priority` | integer | 是 |  | `0` |

- `CHECK ((ends_at > starts_at))`
- `NOT NULL moment_id`
- `NOT NULL starts_at`
- `NOT NULL ends_at`
- `NOT NULL priority`
- `PRIMARY KEY (moment_id)`
- `FOREIGN KEY (moment_id) REFERENCES moments(id)`

<a id="db-web_pages"></a>

### H5页面配置 · `web_pages`

`placements`、`getPage`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `slug` | public_id | 是 | PK | — |
| `title` | varchar(80) | 是 |  | — |
| `url` | text | 是 |  | — |
| `presentation` | text | 是 |  | — |
| `revision` | integer | 是 |  | — |
| `enabled` | boolean | 是 |  | `false` |

- `CHECK ((url ~~ 'https://%'::text))`
- `CHECK ((presentation = ANY (ARRAY['full'::text, 'sheet'::text, 'titleBar'::text])))`
- `CHECK ((revision > 0))`
- `NOT NULL slug`
- `NOT NULL title`
- `NOT NULL url`
- `NOT NULL presentation`
- `NOT NULL revision`
- `NOT NULL enabled`
- `PRIMARY KEY (slug)`

<a id="db-placements"></a>

### 运营推荐位 · `placements`

`placements`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `slot` | public_id | 是 |  | — |
| `title` | varchar(80) | 是 |  | — |
| `image_url` | text | 是 |  | — |
| `page_slug` | public_id | 否 | FK | — |
| `room_id` | public_id | 否 | FK | — |
| `position` | smallint | 是 |  | `0` |
| `starts_at` | timestamptz | 是 |  | — |
| `ends_at` | timestamptz | 是 |  | — |

- `CHECK ((image_url ~~ 'https://%'::text))`
- `CHECK (("position" >= 0))`
- `CHECK ((ends_at > starts_at))`
- `CHECK ((num_nonnulls(page_slug, room_id) = 1))`
- `NOT NULL id`
- `NOT NULL slot`
- `NOT NULL title`
- `NOT NULL image_url`
- `NOT NULL "position"`
- `NOT NULL starts_at`
- `NOT NULL ends_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (page_slug) REFERENCES web_pages(slug)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id)`
- `CREATE INDEX placements_idx ON huaxuan.placements USING btree (slot, "position", starts_at, ends_at)`

<a id="d06"></a>

## 06 语音房与麦位

```mermaid
erDiagram
    direction TB
    rooms["语音房间 · rooms"] {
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
    room_favorites["房间收藏 · room_favorites"] {
        public_id room_id PK, FK
        public_id user_id PK, FK
        timestamptz created_at
    }
    room_presence["房间在线成员 · room_presence"] {
        public_id room_id PK, FK
        public_id user_id PK, FK
        timestamptz valid_until
        public_id session_id
        text role
        boolean muted
    }
    room_seats["房间麦位 · room_seats"] {
        public_id room_id PK, FK
        smallint seat PK
        public_id user_id FK
        boolean locked
        boolean mic_on
        bigint revision
    }
    seat_requests["上麦申请 · seat_requests"] {
        public_id id PK
        public_id room_id FK
        smallint seat FK
        public_id user_id FK
        text status
        timestamptz created_at
    }
    room_events["房间事件与公屏 · room_events"] {
        bigint seq PK
        public_id room_id FK
        public_id actor_id FK
        text kind
        jsonb payload
        timestamptz created_at
    }
    profiles ||--o{ rooms : "owner_id"
    rooms ||--o{ room_favorites : "room_id"
    profiles ||--o{ room_favorites : "user_id"
    rooms ||--o{ room_presence : "room_id"
    profiles ||--o{ room_presence : "user_id"
    rooms ||--o{ room_seats : "room_id"
    room_presence |o--o| room_seats : "room_id, user_id"
    profiles ||--o{ seat_requests : "user_id"
    room_seats ||--o{ seat_requests : "room_id, seat"
    rooms ||--o{ room_events : "room_id"
    profiles ||--o{ room_events : "actor_id"
```

<a id="db-rooms"></a>

### 语音房间 · `rooms`

`listRooms`、`createRoom`、`placements`、`getRoom`、`joinRoom`、`closeRoom`、`moderateMember`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `owner_id` | public_id | 是 | FK | — |
| `title` | varchar(80) | 是 |  | — |
| `category` | varchar(40) | 是 |  | — |
| `avatar` | smallint | 是 |  | — |
| `popularity` | integer | 是 |  | `0` |
| `playing` | boolean | 是 |  | `false` |
| `rank_score` | integer | 是 |  | `0` |
| `closed_at` | timestamptz | 否 |  | — |

- `CHECK ((btrim((title)::text) <> ''::text))`
- `CHECK (((avatar >= 1) AND (avatar <= 7)))`
- `CHECK ((popularity >= 0))`
- `NOT NULL id`
- `NOT NULL owner_id`
- `NOT NULL title`
- `NOT NULL category`
- `NOT NULL avatar`
- `NOT NULL popularity`
- `NOT NULL playing`
- `NOT NULL rank_score`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (owner_id) REFERENCES profiles(user_id)`
- `CREATE INDEX rooms_lobby_idx ON huaxuan.rooms USING btree (rank_score DESC, id) WHERE (closed_at IS NULL)`
- `CREATE INDEX rooms_owner_idx ON huaxuan.rooms USING btree (owner_id)`

<a id="db-room_favorites"></a>

### 房间收藏 · `room_favorites`

`listRooms`、`favoriteRoom`、`unfavoriteRoom`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `room_id` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `NOT NULL room_id`
- `NOT NULL user_id`
- `NOT NULL created_at`
- `PRIMARY KEY (room_id, user_id)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE CASCADE`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `CREATE INDEX favorites_user_idx ON huaxuan.room_favorites USING btree (user_id, room_id)`

<a id="db-room_presence"></a>

### 房间在线成员 · `room_presence`

`listRooms`、`getRoom`、`joinRoom`、`heartbeat`、`leaveRoom`、`closeRoom`、`getMembers`、`moderateMember`、`requestSeat`、`listSeatRequests`、`decideSeat`、`editSeat`、`postRoomText`、`pollEvents`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `room_id` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |
| `valid_until` | timestamptz | 是 |  | — |
| `session_id` | public_id | 否 |  | — |
| `role` | text | 是 |  | `'listener'::text` |
| `muted` | boolean | 是 |  | `false` |

- `NOT NULL room_id`
- `NOT NULL user_id`
- `NOT NULL valid_until`
- `PRIMARY KEY (room_id, user_id)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE CASCADE`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `NOT NULL role`
- `NOT NULL muted`
- `CHECK ((role = ANY (ARRAY['host'::text, 'moderator'::text, 'listener'::text])))`
- `CREATE INDEX presence_expiry_idx ON huaxuan.room_presence USING btree (valid_until)`
- `CREATE INDEX presence_user_idx ON huaxuan.room_presence USING btree (user_id, room_id)`

<a id="db-room_seats"></a>

### 房间麦位 · `room_seats`

`createRoom`、`getRoom`、`leaveRoom`、`closeRoom`、`moderateMember`、`requestSeat`、`decideSeat`、`editSeat`、`sendGift`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `room_id` | public_id | 是 | PK, FK | — |
| `seat` | smallint | 是 | PK | — |
| `user_id` | public_id | 否 | FK | — |
| `locked` | boolean | 是 |  | `false` |
| `mic_on` | boolean | 是 |  | `false` |
| `revision` | bigint | 是 |  | `0` |

- `CHECK (((seat >= 0) AND (seat <= 8)))`
- `CHECK ((revision >= 0))`
- `CHECK (((NOT locked) OR (user_id IS NULL)))`
- `CHECK (((NOT mic_on) OR (user_id IS NOT NULL)))`
- `NOT NULL room_id`
- `NOT NULL seat`
- `NOT NULL locked`
- `NOT NULL mic_on`
- `NOT NULL revision`
- `PRIMARY KEY (room_id, seat)`
- `UNIQUE (room_id, user_id)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id)`
- `FOREIGN KEY (room_id, user_id) REFERENCES room_presence(room_id, user_id)`

<a id="db-seat_requests"></a>

### 上麦申请 · `seat_requests`

`leaveRoom`、`closeRoom`、`requestSeat`、`listSeatRequests`、`decideSeat`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `room_id` | public_id | 是 | FK | — |
| `seat` | smallint | 是 | FK | — |
| `user_id` | public_id | 是 | FK | — |
| `status` | text | 是 |  | `'pending'::text` |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'rejected'::text, 'cancelled'::text, 'expired'::text])))`
- `NOT NULL id`
- `NOT NULL room_id`
- `NOT NULL seat`
- `NOT NULL user_id`
- `NOT NULL status`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
- `FOREIGN KEY (room_id, seat) REFERENCES room_seats(room_id, seat)`
- `CREATE UNIQUE INDEX pending_seat_idx ON huaxuan.seat_requests USING btree (room_id, user_id) WHERE (status = 'pending'::text)`

<a id="db-room_events"></a>

### 房间事件与公屏 · `room_events`

`getRoom`、`joinRoom`、`leaveRoom`、`closeRoom`、`moderateMember`、`decideSeat`、`editSeat`、`postRoomText`、`pollEvents`、`sendGift`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `seq` | bigint | 是 | PK | IDENTITY |
| `room_id` | public_id | 是 | FK | — |
| `actor_id` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `payload` | jsonb | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((kind = ANY (ARRAY['join'::text, 'leave'::text, 'seat'::text, 'message'::text, 'gift'::text, 'mute'::text, 'kick'::text, 'close'::text])))`
- `CHECK ((jsonb_typeof(payload) = 'object'::text))`
- `NOT NULL seq`
- `NOT NULL room_id`
- `NOT NULL actor_id`
- `NOT NULL kind`
- `NOT NULL payload`
- `NOT NULL created_at`
- `PRIMARY KEY (seq)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id)`
- `FOREIGN KEY (actor_id) REFERENCES profiles(user_id)`
- `CREATE INDEX room_events_idx ON huaxuan.room_events USING btree (room_id, seq)`

<a id="d07"></a>

## 07 充值与金币流水

```mermaid
erDiagram
    direction TB
    wallets["金币账户 · wallets"] {
        public_id user_id PK, FK
        bigint balance
        bigint reserved
        bigint revision
    }
    coin_packages["充值套餐 · coin_packages"] {
        public_id id PK
        integer price_fen
        integer coins
        boolean active
    }
    recharges["充值订单 · recharges"] {
        public_id id PK
        public_id user_id FK
        public_id package_id FK
        integer price_fen
        integer coins
        public_id provider
        varchar provider_ref
        text status
        timestamptz created_at
    }
    payment_events["支付回调去重 · payment_events"] {
        public_id provider PK, FK
        varchar event_id PK
        public_id recharge_id FK
        text kind
        timestamptz received_at
    }
    wallet_entries["金币流水 · wallet_entries"] {
        public_id id PK
        public_id user_id FK
        bigint delta
        bigint balance_after
        text kind
        public_id recharge_id FK
        public_id send_id UK, FK
        public_id order_id FK
        timestamptz created_at
    }
    profiles ||--o| wallets : "user_id"
    wallets ||--o{ recharges : "user_id"
    coin_packages ||--o{ recharges : "package_id"
    recharges ||--o{ payment_events : "recharge_id, provider"
    wallets ||--o{ wallet_entries : "user_id"
    recharges |o--o{ wallet_entries : "recharge_id"
    gift_sends |o--o| wallet_entries : "send_id"
    service_orders |o--o{ wallet_entries : "order_id"
```

<a id="db-wallets"></a>

### 金币账户 · `wallets`

`register`、`createOrder`、`orderDecision`、`callDecision`、`wallet`、`recharge`、`paymentEvent`、`sendGift`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `user_id` | public_id | 是 | PK, FK | — |
| `balance` | bigint | 是 |  | `0` |
| `reserved` | bigint | 是 |  | `0` |
| `revision` | bigint | 是 |  | `0` |

- `CHECK ((balance >= 0))`
- `CHECK (((reserved >= 0) AND (reserved <= balance)))`
- `CHECK ((revision >= 0))`
- `NOT NULL user_id`
- `NOT NULL balance`
- `NOT NULL reserved`
- `NOT NULL revision`
- `PRIMARY KEY (user_id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`

<a id="db-coin_packages"></a>

### 充值套餐 · `coin_packages`

`coinPackages`、`recharge`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `price_fen` | integer | 是 |  | — |
| `coins` | integer | 是 |  | — |
| `active` | boolean | 是 |  | `false` |

- `CHECK ((price_fen > 0))`
- `CHECK ((coins > 0))`
- `NOT NULL id`
- `NOT NULL price_fen`
- `NOT NULL coins`
- `NOT NULL active`
- `PRIMARY KEY (id)`

<a id="db-recharges"></a>

### 充值订单 · `recharges`

`recharge`、`getRecharge`、`paymentEvent`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `user_id` | public_id | 是 | FK | — |
| `package_id` | public_id | 是 | FK | — |
| `price_fen` | integer | 是 |  | — |
| `coins` | integer | 是 |  | — |
| `provider` | public_id | 是 |  | — |
| `provider_ref` | varchar(128) | 否 |  | — |
| `status` | text | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((price_fen > 0))`
- `CHECK ((coins > 0))`
- `CHECK ((status = ANY (ARRAY['pending'::text, 'paid'::text, 'closed'::text, 'refunded'::text])))`
- `CHECK (((status <> ALL (ARRAY['paid'::text, 'refunded'::text])) OR (provider_ref IS NOT NULL)))`
- `NOT NULL id`
- `NOT NULL user_id`
- `NOT NULL package_id`
- `NOT NULL price_fen`
- `NOT NULL coins`
- `NOT NULL provider`
- `NOT NULL status`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `UNIQUE (provider, provider_ref)`
- `UNIQUE (id, provider)`
- `FOREIGN KEY (user_id) REFERENCES wallets(user_id)`
- `FOREIGN KEY (package_id) REFERENCES coin_packages(id)`
- `CREATE INDEX recharges_owner_idx ON huaxuan.recharges USING btree (user_id, created_at DESC)`

<a id="db-payment_events"></a>

### 支付回调去重 · `payment_events`

`paymentEvent`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `provider` | public_id | 是 | PK, FK | — |
| `event_id` | varchar(128) | 是 | PK | — |
| `recharge_id` | public_id | 是 | FK | — |
| `kind` | text | 是 |  | — |
| `received_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((kind = ANY (ARRAY['paid'::text, 'refunded'::text])))`
- `NOT NULL provider`
- `NOT NULL event_id`
- `NOT NULL recharge_id`
- `NOT NULL kind`
- `NOT NULL received_at`
- `PRIMARY KEY (provider, event_id)`
- `UNIQUE (recharge_id, kind)`
- `FOREIGN KEY (recharge_id, provider) REFERENCES recharges(id, provider)`

<a id="db-wallet_entries"></a>

### 金币流水 · `wallet_entries`

`callDecision`、`ledger`、`paymentEvent`、`sendGift`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `user_id` | public_id | 是 | FK | — |
| `delta` | bigint | 是 |  | — |
| `balance_after` | bigint | 是 |  | — |
| `kind` | text | 是 |  | — |
| `recharge_id` | public_id | 否 | FK | — |
| `send_id` | public_id | 否 | UK, FK | — |
| `order_id` | public_id | 否 | FK | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((delta <> 0))`
- `CHECK ((balance_after >= 0))`
- `CHECK ((kind = ANY (ARRAY['recharge'::text, 'chargeback'::text, 'gift'::text, 'order'::text, 'refund'::text])))`
- `CHECK ((num_nonnulls(recharge_id, send_id, order_id) = 1))`
- `CHECK (((kind = ANY (ARRAY['recharge'::text, 'chargeback'::text])) = (recharge_id IS NOT NULL)))`
- `CHECK (((kind = 'gift'::text) = (send_id IS NOT NULL)))`
- `CHECK (((delta > 0) = (kind = ANY (ARRAY['recharge'::text, 'refund'::text]))))`
- `NOT NULL id`
- `NOT NULL user_id`
- `NOT NULL delta`
- `NOT NULL balance_after`
- `NOT NULL kind`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `UNIQUE (kind, recharge_id)`
- `UNIQUE (send_id)`
- `UNIQUE (kind, order_id)`
- `FOREIGN KEY (user_id) REFERENCES wallets(user_id)`
- `FOREIGN KEY (recharge_id) REFERENCES recharges(id)`
- `FOREIGN KEY (send_id) REFERENCES gift_sends(id)`
- `FOREIGN KEY (order_id) REFERENCES service_orders(id)`
- `CREATE INDEX ledger_idx ON huaxuan.wallet_entries USING btree (user_id, created_at DESC, id DESC)`

<a id="d08"></a>

## 08 礼物与收礼人

```mermaid
erDiagram
    direction TB
    gifts["礼物目录 · gifts"] {
        public_id id PK
        varchar title
        text image_url
        integer coins
        boolean active
    }
    gift_sends["赠礼记录 · gift_sends"] {
        public_id id PK
        public_id sender_id FK
        public_id gift_id FK
        public_id room_id FK
        integer unit_coins
        integer quantity
        timestamptz created_at
    }
    gift_recipients["礼物接收人 · gift_recipients"] {
        public_id send_id PK, FK
        public_id user_id PK, FK
    }
    wallets ||--o{ gift_sends : "sender_id"
    gifts ||--o{ gift_sends : "gift_id"
    rooms |o--o{ gift_sends : "room_id"
    gift_sends ||--o{ gift_recipients : "send_id"
    profiles ||--o{ gift_recipients : "user_id"
```

<a id="db-gifts"></a>

### 礼物目录 · `gifts`

`gifts`、`sendGift`、`giftWall`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `title` | varchar(40) | 是 |  | — |
| `image_url` | text | 是 |  | — |
| `coins` | integer | 是 |  | — |
| `active` | boolean | 是 |  | `false` |

- `CHECK ((image_url ~~ 'https://%'::text))`
- `CHECK ((coins > 0))`
- `NOT NULL id`
- `NOT NULL title`
- `NOT NULL image_url`
- `NOT NULL coins`
- `NOT NULL active`
- `PRIMARY KEY (id)`

<a id="db-gift_sends"></a>

### 赠礼记录 · `gift_sends`

`sendGift`、`giftWall`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `id` | public_id | 是 | PK | — |
| `sender_id` | public_id | 是 | FK | — |
| `gift_id` | public_id | 是 | FK | — |
| `room_id` | public_id | 否 | FK | — |
| `unit_coins` | integer | 是 |  | — |
| `quantity` | integer | 是 |  | — |
| `created_at` | timestamptz | 是 |  | `now()` |

- `CHECK ((unit_coins > 0))`
- `CHECK (((quantity >= 1) AND (quantity <= 999)))`
- `NOT NULL id`
- `NOT NULL sender_id`
- `NOT NULL gift_id`
- `NOT NULL unit_coins`
- `NOT NULL quantity`
- `NOT NULL created_at`
- `PRIMARY KEY (id)`
- `FOREIGN KEY (sender_id) REFERENCES wallets(user_id)`
- `FOREIGN KEY (gift_id) REFERENCES gifts(id)`
- `FOREIGN KEY (room_id) REFERENCES rooms(id)`
- `CREATE INDEX gift_history_idx ON huaxuan.gift_sends USING btree (room_id, created_at DESC)`

<a id="db-gift_recipients"></a>

### 礼物接收人 · `gift_recipients`

`sendGift`、`giftWall`

| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |
|---|---|---|---|---|
| `send_id` | public_id | 是 | PK, FK | — |
| `user_id` | public_id | 是 | PK, FK | — |

- `NOT NULL send_id`
- `NOT NULL user_id`
- `PRIMARY KEY (send_id, user_id)`
- `FOREIGN KEY (send_id) REFERENCES gift_sends(id)`
- `FOREIGN KEY (user_id) REFERENCES profiles(user_id)`
