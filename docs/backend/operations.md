# 接口与数据表对照 · 0.3.0

共 91 个 HTTP 操作。Flutter 基础调用 14 个，本地 Mock 删除 2 个，待实现设计 75 个。状态针对调用来源，均未连接真实服务端。

[导入 OpenAPI](../openapi.json) · [业务规则](extensions.md) · [字段与 ER 图](dictionary.md)

路径中的 id 在 conversations 下表示对方用户 ID。参数后的星号表示必填。列表字段按数组描述，字段类型、枚举、校验和响应结构详见 OpenAPI。

## auth

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 获取登录验证码 · 基础<br>`sendSms` | `POST /api/v1/auth/sms` | SmsRequest | SmsResult | [sms_challenges](dictionary.md#db-sms_challenges) |
| 验证码登录 · 基础<br>`login` | `POST /api/v1/auth/login` | LoginRequest | Session | [accounts](dictionary.md#db-accounts)、[sms_challenges](dictionary.md#db-sms_challenges)、[auth_sessions](dictionary.md#db-auth_sessions) |
| 退出当前会话 · 基础<br>`logout` | `DELETE /api/v1/auth/session` | — | Ok | [auth_sessions](dictionary.md#db-auth_sessions) |
| 密码登录 · 设计<br>`passwordLogin` | `POST /api/v1/auth/password` | phone*、password* | Session | [accounts](dictionary.md#db-accounts)、[password_credentials](dictionary.md#db-password_credentials)、[auth_sessions](dictionary.md#db-auth_sessions) |
| 短信验证并注册 · 设计<br>`register` | `POST /api/v1/auth/register` | phone*、code*、name*、age*、gender*、password | Session | [accounts](dictionary.md#db-accounts)、[sms_challenges](dictionary.md#db-sms_challenges)、[profiles](dictionary.md#db-profiles)、[password_credentials](dictionary.md#db-password_credentials)、[auth_sessions](dictionary.md#db-auth_sessions)、[wallets](dictionary.md#db-wallets) |
| 短信验证重设密码并撤销历史登录 · 设计<br>`resetPassword` | `POST /api/v1/auth/reset` | phone*、code*、newPassword* | Ok | [accounts](dictionary.md#db-accounts)、[sms_challenges](dictionary.md#db-sms_challenges)、[password_credentials](dictionary.md#db-password_credentials)、[auth_sessions](dictionary.md#db-auth_sessions) |

## me

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 当前用户资料 · 基础<br>`getMe` | `GET /api/v1/me` | — | Profile | [profiles](dictionary.md#db-profiles)、[profile_labels](dictionary.md#db-profile_labels) |
| 编辑本人资料 · 设计<br>`editProfile` | `PATCH /api/v1/me` | name、bio、city、tags | Profile | [profiles](dictionary.md#db-profiles)、[profile_labels](dictionary.md#db-profile_labels) |
| 替换本人展示媒体 · 设计<br>`updateShowcase` | `PUT /api/v1/me/showcase` | photos*、avatarId、voiceId | Ok | [profile_media](dictionary.md#db-profile_media)、[media_assets](dictionary.md#db-media_assets) |
| 联系人及关注列表 · 设计<br>`contacts` | `GET /api/v1/me/contacts` | cursor、limit、kind | items*、nextCursor | [profiles](dictionary.md#db-profiles)、[follows](dictionary.md#db-follows)、[relationships](dictionary.md#db-relationships)、[contact_settings](dictionary.md#db-contact_settings) |
| 分渠道查询未读数 · 设计<br>`getUnread` | `GET /api/v1/me/unread` | — | privateCount*、systemCount*、squareCount* | [notifications](dictionary.md#db-notifications)、[messages](dictionary.md#db-messages)、[conversation_state](dictionary.md#db-conversation_state)、[hidden_messages](dictionary.md#db-hidden_messages) |
| 清除私聊及系统未读，保留广场 · 设计<br>`clearUnread` | `POST /api/v1/me/unread/clear` | — | privateCount*、systemCount*、squareCount* | [notifications](dictionary.md#db-notifications)、[conversation_state](dictionary.md#db-conversation_state)、[messages](dictionary.md#db-messages) |
| 查询通知偏好 · 设计<br>`getSettings` | `GET /api/v1/me/notifications` | — | enabled*、gift*、constellation*、invitation*、effects*、sound*、vibrate* | [notification_preferences](dictionary.md#db-notification_preferences) |
| 保存通知偏好 · 设计<br>`updateSettings` | `PUT /api/v1/me/notifications` | enabled*、gift*、constellation*、invitation*、effects*、sound*、vibrate* | enabled*、gift*、constellation*、invitation*、effects*、sound*、vibrate* | [notification_preferences](dictionary.md#db-notification_preferences) |
| 快捷回复列表 · 设计<br>`listReplies` | `GET /api/v1/me/replies` | — | items*、nextCursor | [quick_replies](dictionary.md#db-quick_replies) |
| 保存快捷文字或语音 · 设计<br>`createReply` | `POST /api/v1/me/replies` | text* 或 voiceId* | id*、text、voiceId | [quick_replies](dictionary.md#db-quick_replies)、[media_assets](dictionary.md#db-media_assets) |
| 删除本人快捷回复 · 设计<br>`deleteReply` | `DELETE /api/v1/me/replies/{id}` | — | Ok | [quick_replies](dictionary.md#db-quick_replies) |

## profiles

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 推荐或搜索用户 · 基础<br>`findProfiles` | `GET /api/v1/profiles` | q | Profiles | [profiles](dictionary.md#db-profiles)、[profile_labels](dictionary.md#db-profile_labels) |
| 查看用户主页 · 基础<br>`getProfile` | `GET /api/v1/profiles/{id}` | — | Profile | [profiles](dictionary.md#db-profiles)、[profile_labels](dictionary.md#db-profile_labels) |
| 查看头像框、徽章、相册及语音 · 设计<br>`showcase` | `GET /api/v1/profiles/{id}/showcase` | — | photos*、badges*、avatarId、voiceId | [profile_media](dictionary.md#db-profile_media)、[profile_badges](dictionary.md#db-profile_badges)、[media_assets](dictionary.md#db-media_assets) |
| 关注 · 设计<br>`follow` | `PUT /api/v1/profiles/{id}/follow` | — | following*、mutual* | [follows](dictionary.md#db-follows) |
| 取消关注 · 设计<br>`unfollow` | `DELETE /api/v1/profiles/{id}/follow` | — | following*、mutual* | [follows](dictionary.md#db-follows) |
| 亲密互动面板及今日任务 · 设计<br>`getIntimacy` | `GET /api/v1/profiles/{id}/intimacy` | — | days*、today*、last30Days*、temperatureHundredths*、tasks*、kind、relationshipId | [relationships](dictionary.md#db-relationships)、[intimacy_events](dictionary.md#db-intimacy_events)、[messages](dictionary.md#db-messages) |
| 陪伴轨迹 · 设计<br>`intimacyHistory` | `GET /api/v1/profiles/{id}/intimacy/history` | cursor、limit | items*、nextCursor | [intimacy_events](dictionary.md#db-intimacy_events) |

## rooms

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 房间大厅 · 基础<br>`listRooms` | `GET /api/v1/rooms` | — | Rooms | [rooms](dictionary.md#db-rooms)、[room_presence](dictionary.md#db-room_presence)、[room_favorites](dictionary.md#db-room_favorites)、[follows](dictionary.md#db-follows) |
| 创建语音房及九个麦位 · 设计<br>`createRoom` | `POST /api/v1/rooms` | Idempotency-Key*、title*、category*、avatar* | room*、seats*、eventSeq* | [rooms](dictionary.md#db-rooms)、[room_seats](dictionary.md#db-room_seats)、[request_keys](dictionary.md#db-request_keys) |
| 收藏房间 · 设计<br>`favoriteRoom` | `PUT /api/v1/rooms/{id}/favorite` | — | favorite* | [room_favorites](dictionary.md#db-room_favorites) |
| 取消收藏 · 设计<br>`unfavoriteRoom` | `DELETE /api/v1/rooms/{id}/favorite` | — | favorite* | [room_favorites](dictionary.md#db-room_favorites) |
| 房间与麦位快照 · 设计<br>`getRoom` | `GET /api/v1/rooms/{id}` | — | room*、seats*、eventSeq* | [rooms](dictionary.md#db-rooms)、[room_presence](dictionary.md#db-room_presence)、[room_seats](dictionary.md#db-room_seats)、[room_events](dictionary.md#db-room_events) |
| 加入房间获取实时凭证 · 设计<br>`joinRoom` | `POST /api/v1/rooms/{id}/join` | — | sessionId*、rtc*、snapshot* | [rooms](dictionary.md#db-rooms)、[room_presence](dictionary.md#db-room_presence)、[room_events](dictionary.md#db-room_events) |
| 续期并按需刷新实时凭证 · 设计<br>`heartbeat` | `PUT /api/v1/rooms/{id}/heartbeat` | sessionId* | validUntil*、rtc | [room_presence](dictionary.md#db-room_presence) |
| 退出当前会话并释放麦位 · 设计<br>`leaveRoom` | `DELETE /api/v1/rooms/{id}/sessions/{sessionId}` | — | Ok | [room_presence](dictionary.md#db-room_presence)、[room_seats](dictionary.md#db-room_seats)、[seat_requests](dictionary.md#db-seat_requests)、[room_events](dictionary.md#db-room_events) |
| 房主关闭房间 · 设计<br>`closeRoom` | `POST /api/v1/rooms/{id}/close` | — | Ok | [rooms](dictionary.md#db-rooms)、[room_seats](dictionary.md#db-room_seats)、[room_presence](dictionary.md#db-room_presence)、[room_events](dictionary.md#db-room_events)、[seat_requests](dictionary.md#db-seat_requests) |
| 查询有效在房成员 · 设计<br>`getMembers` | `GET /api/v1/rooms/{id}/members` | cursor、limit | items*、nextCursor | [room_presence](dictionary.md#db-room_presence) |
| 房主或管理员操作成员 · 设计<br>`moderateMember` | `POST /api/v1/rooms/{id}/members/{userId}/action` | action* | Ok | [room_presence](dictionary.md#db-room_presence)、[rooms](dictionary.md#db-rooms)、[room_seats](dictionary.md#db-room_seats)、[room_events](dictionary.md#db-room_events) |
| 申请普通麦位 · 设计<br>`requestSeat` | `POST /api/v1/rooms/{id}/requests` | seat* | id*、seat*、userId*、status* | [seat_requests](dictionary.md#db-seat_requests)、[room_presence](dictionary.md#db-room_presence)、[room_seats](dictionary.md#db-room_seats) |
| 房管查看上麦申请 · 设计<br>`listSeatRequests` | `GET /api/v1/rooms/{id}/requests` | — | items*、nextCursor | [seat_requests](dictionary.md#db-seat_requests)、[room_presence](dictionary.md#db-room_presence) |
| 审批上麦或本人取消 · 设计<br>`decideSeat` | `POST /api/v1/rooms/{id}/requests/{requestId}/decision` | action*、revision* | id*、seat*、userId*、status* | [seat_requests](dictionary.md#db-seat_requests)、[room_seats](dictionary.md#db-room_seats)、[room_presence](dictionary.md#db-room_presence)、[room_events](dictionary.md#db-room_events) |
| 更新麦位与麦克风 · 设计<br>`editSeat` | `PUT /api/v1/rooms/{id}/seats/{seat}` | action*、revision* | seat*、locked*、micOn*、revision*、userId | [room_seats](dictionary.md#db-room_seats)、[room_presence](dictionary.md#db-room_presence)、[room_events](dictionary.md#db-room_events) |
| 发送公屏文字 · 设计<br>`postRoomText` | `POST /api/v1/rooms/{id}/messages` | text* | seq* | [room_events](dictionary.md#db-room_events)、[room_presence](dictionary.md#db-room_presence) |
| 断线后补拉已提交事件 · 设计<br>`pollEvents` | `GET /api/v1/rooms/{id}/events` | afterSeq、limit | items*、nextCursor | [room_events](dictionary.md#db-room_events)、[room_presence](dictionary.md#db-room_presence) |
| 房间礼物墙 · 设计<br>`giftWall` | `GET /api/v1/rooms/{id}/gifts` | cursor、limit | items*、nextCursor | [gift_sends](dictionary.md#db-gift_sends)、[gift_recipients](dictionary.md#db-gift_recipients)、[gifts](dictionary.md#db-gifts) |

## moments

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 动态广场 · 基础<br>`listMoments` | `GET /api/v1/moments` | — | Moments | [moments](dictionary.md#db-moments)、[profiles](dictionary.md#db-profiles)、[moment_media](dictionary.md#db-moment_media)、[moment_topics](dictionary.md#db-moment_topics)、[moment_likes](dictionary.md#db-moment_likes) |
| 发布动态并送审 · 设计<br>`createMoment` | `POST /api/v1/moments` | Idempotency-Key*、text*、mediaIds、topicIds | id*、moderation* | [moments](dictionary.md#db-moments)、[moment_media](dictionary.md#db-moment_media)、[moment_topics](dictionary.md#db-moment_topics)、[media_assets](dictionary.md#db-media_assets)、[request_keys](dictionary.md#db-request_keys) |
| 点赞 · 设计<br>`likeMoment` | `PUT /api/v1/moments/{id}/like` | — | liked*、likeCount* | [moment_likes](dictionary.md#db-moment_likes)、[moments](dictionary.md#db-moments) |
| 取消点赞 · 设计<br>`unlikeMoment` | `DELETE /api/v1/moments/{id}/like` | — | liked*、likeCount* | [moment_likes](dictionary.md#db-moment_likes)、[moments](dictionary.md#db-moments) |
| 移除本人动态 · 设计<br>`removeMoment` | `DELETE /api/v1/moments/{id}` | — | Ok | [moments](dictionary.md#db-moments) |

## conversations

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 发送私聊文字 · 基础<br>`sendMessage` | `POST /api/v1/conversations/{id}/messages` | NewMessage 或 MediaMessage | Message | [conversations](dictionary.md#db-conversations)、[messages](dictionary.md#db-messages)、[media_assets](dictionary.md#db-media_assets)、[contact_settings](dictionary.md#db-contact_settings) |
| 按时间正序查看消息 · 基础<br>`listMessages` | `GET /api/v1/conversations/{id}/messages` | — | Messages | [messages](dictionary.md#db-messages)、[hidden_messages](dictionary.md#db-hidden_messages)、[conversation_state](dictionary.md#db-conversation_state)、[media_assets](dictionary.md#db-media_assets) |
| 按最新消息倒序查看会话 · 基础<br>`listConversations` | `GET /api/v1/conversations` | — | Conversations | [conversations](dictionary.md#db-conversations)、[messages](dictionary.md#db-messages)、[conversation_state](dictionary.md#db-conversation_state)、[hidden_messages](dictionary.md#db-hidden_messages)、[contact_settings](dictionary.md#db-contact_settings) |
| 批量隐藏本人的会话历史 · Mock<br>`hideThreads` | `DELETE /api/v1/conversations` | ids* | Ok | [conversation_state](dictionary.md#db-conversation_state)、[messages](dictionary.md#db-messages) |
| 推进本人已读游标 · 设计<br>`markRead` | `PUT /api/v1/conversations/{id}/read` | lastReadMessageId* | unreadCount*、pinned* | [conversation_state](dictionary.md#db-conversation_state)、[messages](dictionary.md#db-messages) |
| 置顶或取消置顶 · 设计<br>`pinThread` | `PUT /api/v1/conversations/{id}/pin` | pinned* | unreadCount*、pinned* | [conversation_state](dictionary.md#db-conversation_state) |
| 仅本人隐藏消息 · Mock<br>`hideMessage` | `DELETE /api/v1/conversations/{id}/messages/{messageId}` | — | Ok | [hidden_messages](dictionary.md#db-hidden_messages)、[messages](dictionary.md#db-messages) |
| 搜索本人可见文字消息 · 设计<br>`searchThread` | `GET /api/v1/conversations/{id}/search` | q*、cursor、limit | items*、nextCursor | [messages](dictionary.md#db-messages)、[hidden_messages](dictionary.md#db-hidden_messages)、[conversation_state](dictionary.md#db-conversation_state) |

## matches

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 发布陪伴需求 · 基础<br>`publishMatch` | `POST /api/v1/matches` | NewMatch | Match | [match_requests](dictionary.md#db-match_requests) |
| 查询匹配状态与候选人 · 基础<br>`getMatch` | `GET /api/v1/matches/{id}` | — | Match | [match_requests](dictionary.md#db-match_requests)、[match_candidates](dictionary.md#db-match_candidates) |
| 取消匹配 · 基础<br>`cancelMatch` | `DELETE /api/v1/matches/{id}` | — | Ok | [match_requests](dictionary.md#db-match_requests)、[match_candidates](dictionary.md#db-match_candidates) |

## media

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 申请限时上传地址 · 设计<br>`prepareUpload` | `POST /api/v1/media` | kind*、purpose*、mime*、bytes* | mediaId*、putUrl*、expiresAt* | [media_assets](dictionary.md#db-media_assets) |
| 检查对象并确认上传 · 设计<br>`completeUpload` | `POST /api/v1/media/{id}/complete` | — | Media | [media_assets](dictionary.md#db-media_assets) |
| 按用途鉴权后刷新访问地址 · 设计<br>`getMedia` | `GET /api/v1/media/{id}` | — | Media | [media_assets](dictionary.md#db-media_assets)、[messages](dictionary.md#db-messages)、[profile_media](dictionary.md#db-profile_media)、[moment_media](dictionary.md#db-moment_media) |

## discovery

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 按条件筛选陪伴用户 · 设计<br>`discoverProfiles` | `GET /api/v1/discovery/profiles` | cursor、limit、tab、gender、role、skill、ageMin、ageMax、priceMin、priceMax、tone | items*、nextCursor | [profiles](dictionary.md#db-profiles)、[profile_labels](dictionary.md#db-profile_labels) |
| 获取展示期内的运营位 · 设计<br>`placements` | `GET /api/v1/discovery/layout` | slot | items*、nextCursor | [placements](dictionary.md#db-placements)、[web_pages](dictionary.md#db-web_pages)、[rooms](dictionary.md#db-rooms) |

## square

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 广场头条及话题 · 设计<br>`highlights` | `GET /api/v1/square/highlights` | — | topics*、headlines* | [featured_moments](dictionary.md#db-featured_moments)、[topics](dictionary.md#db-topics)、[moments](dictionary.md#db-moments) |

## pages

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| H5 页面入口配置 · 设计<br>`getPage` | `GET /api/v1/pages/{slug}` | — | url*、title*、presentation*、revision* | [web_pages](dictionary.md#db-web_pages) |

## notifications

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 拉取本人站内通知 · 设计<br>`listNotifications` | `GET /api/v1/notifications` | cursor、limit、channel | items*、nextCursor | [notifications](dictionary.md#db-notifications) |
| 按渠道标记已读 · 设计<br>`readNotices` | `PUT /api/v1/notifications/read` | channel*、throughId* | Ok | [notifications](dictionary.md#db-notifications) |
| 移除本人通知 · 设计<br>`hideNotice` | `DELETE /api/v1/notifications/{id}` | — | Ok | [notifications](dictionary.md#db-notifications) |

## contacts

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 查询私有备注及拉黑状态 · 设计<br>`getContact` | `GET /api/v1/contacts/{id}` | — | note*、blocked* | [contact_settings](dictionary.md#db-contact_settings) |
| 替换备注，省略照片即移除 · 设计<br>`setNote` | `PUT /api/v1/contacts/{id}/note` | alias*、description*、photoId | alias*、description*、photoId | [contact_settings](dictionary.md#db-contact_settings)、[media_assets](dictionary.md#db-media_assets) |
| 拉黑或解除拉黑 · 设计<br>`block` | `PUT /api/v1/contacts/{id}/block` | blocked* | Ok | [contact_settings](dictionary.md#db-contact_settings) |

## reports

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 提交用户举报 · 设计<br>`report` | `POST /api/v1/reports` | Idempotency-Key*、targetId*、reason*、description*、evidenceId | id*、status* | [reports](dictionary.md#db-reports)、[media_assets](dictionary.md#db-media_assets)、[request_keys](dictionary.md#db-request_keys) |

## relationships

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 查询本人收到及发出的申请 · 设计<br>`listRequests` | `GET /api/v1/relationships/requests` | cursor、limit | items*、nextCursor | [relationship_requests](dictionary.md#db-relationship_requests) |
| 发起好友、亲友或挚爱申请 · 设计<br>`invite` | `POST /api/v1/relationships/requests` | Idempotency-Key*、peerId*、kind* | id*、senderId*、peerId*、kind*、state*、expiresAt* | [relationship_requests](dictionary.md#db-relationship_requests)、[contact_settings](dictionary.md#db-contact_settings)、[request_keys](dictionary.md#db-request_keys) |
| 处理未到期申请 · 设计<br>`decideInvite` | `POST /api/v1/relationships/requests/{id}/decision` | action* | id*、senderId*、peerId*、kind*、state*、expiresAt* | [relationship_requests](dictionary.md#db-relationship_requests)、[relationships](dictionary.md#db-relationships)、[cp_members](dictionary.md#db-cp_members) |
| 解除本人亲密关系 · 设计<br>`endRelation` | `DELETE /api/v1/relationships/{id}` | — | Ok | [relationships](dictionary.md#db-relationships)、[cp_members](dictionary.md#db-cp_members) |

## orders

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 创建订单并预留金币 · 设计<br>`createOrder` | `POST /api/v1/orders` | Idempotency-Key*、sellerId*、service*、maxMinutes* | id*、buyerId*、sellerId*、service*、rate*、maxMinutes*、status*、charged*、createdAt* | [service_orders](dictionary.md#db-service_orders)、[wallets](dictionary.md#db-wallets)、[profiles](dictionary.md#db-profiles)、[request_keys](dictionary.md#db-request_keys) |
| 查询本人订单 · 设计<br>`orders` | `GET /api/v1/orders` | cursor、limit | items*、nextCursor | [service_orders](dictionary.md#db-service_orders) |
| 查看订单 · 设计<br>`order` | `GET /api/v1/orders/{id}` | — | id*、buyerId*、sellerId*、service*、rate*、maxMinutes*、status*、charged*、createdAt* | [service_orders](dictionary.md#db-service_orders) |
| 接单、拒单或取消 · 设计<br>`orderDecision` | `POST /api/v1/orders/{id}/decision` | Idempotency-Key*、action* | id*、buyerId*、sellerId*、service*、rate*、maxMinutes*、status*、charged*、createdAt* | [service_orders](dictionary.md#db-service_orders)、[wallets](dictionary.md#db-wallets)、[request_keys](dictionary.md#db-request_keys) |
| 发起订单通话 · 设计<br>`startCall` | `POST /api/v1/orders/{id}/calls` | Idempotency-Key* | id*、orderId*、state*、rtc、startedAt、endedAt | [service_orders](dictionary.md#db-service_orders)、[calls](dictionary.md#db-calls)、[request_keys](dictionary.md#db-request_keys) |

## calls

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 查看通话并刷新实时凭证 · 设计<br>`getCall` | `GET /api/v1/calls/{id}` | — | id*、orderId*、state*、rtc、startedAt、endedAt | [calls](dictionary.md#db-calls)、[service_orders](dictionary.md#db-service_orders) |
| 接听、拒绝或挂断 · 设计<br>`callDecision` | `POST /api/v1/calls/{id}/decision` | Idempotency-Key*、action* | id*、orderId*、state*、rtc、startedAt、endedAt | [calls](dictionary.md#db-calls)、[service_orders](dictionary.md#db-service_orders)、[wallets](dictionary.md#db-wallets)、[wallet_entries](dictionary.md#db-wallet_entries)、[request_keys](dictionary.md#db-request_keys) |

## wallet

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 本人余额及冻结金额 · 设计<br>`wallet` | `GET /api/v1/wallet` | — | balance*、reserved*、available* | [wallets](dictionary.md#db-wallets) |
| 分页查询本人金币流水 · 设计<br>`ledger` | `GET /api/v1/wallet/entries` | cursor、limit | items*、nextCursor | [wallet_entries](dictionary.md#db-wallet_entries) |
| 可售套餐及人民币分价 · 设计<br>`coinPackages` | `GET /api/v1/wallet/packages` | — | items*、nextCursor | [coin_packages](dictionary.md#db-coin_packages) |
| 创建充值单 · 设计<br>`recharge` | `POST /api/v1/wallet/recharges` | Idempotency-Key*、packageId*、provider* | id*、status*、priceFen*、coins*、paymentUrl | [coin_packages](dictionary.md#db-coin_packages)、[recharges](dictionary.md#db-recharges)、[wallets](dictionary.md#db-wallets)、[request_keys](dictionary.md#db-request_keys) |
| 查询本人充值结果 · 设计<br>`getRecharge` | `GET /api/v1/wallet/recharges/{id}` | — | id*、status*、priceFen*、coins*、paymentUrl | [recharges](dictionary.md#db-recharges) |

## payments

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 验签后的支付适配器事件 · 设计<br>`paymentEvent` | `POST /api/callback/payments/{provider}/events` | eventId*、providerRef*、rechargeId*、kind*、priceFen*、currency* | Ok | [payment_events](dictionary.md#db-payment_events)、[recharges](dictionary.md#db-recharges)、[wallet_entries](dictionary.md#db-wallet_entries)、[wallets](dictionary.md#db-wallets) |

## gifts

| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |
|---|---|---|---|---|
| 查询礼物面板 · 设计<br>`gifts` | `GET /api/v1/gifts` | — | items*、nextCursor | [gifts](dictionary.md#db-gifts) |
| 私聊或房间赠礼 · 设计<br>`sendGift` | `POST /api/v1/gifts/send` | Idempotency-Key*、giftId*、quantity*、recipientIds*、roomId | id*、totalCoins*、recipientIds*、balanceAfter* | [gifts](dictionary.md#db-gifts)、[gift_sends](dictionary.md#db-gift_sends)、[gift_recipients](dictionary.md#db-gift_recipients)、[wallets](dictionary.md#db-wallets)、[wallet_entries](dictionary.md#db-wallet_entries)、[room_seats](dictionary.md#db-room_seats)、[room_events](dictionary.md#db-room_events)、[request_keys](dictionary.md#db-request_keys) |
