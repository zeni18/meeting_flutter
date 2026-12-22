# 依照原版界面推测的下一版需求

范围来自 [实机记录](../ui-audit.md)。下表中的路径、字段、权限与表名都是建议，尚未由 Flutter 调用，未计入现行 OpenAPI 或建表脚本。实现时先用 Mock 跑通页面，再把请求收录到契约。

## 先补齐首屏内容

| 界面证据 | 建议请求 | 建议响应与约束 | 数据来源 |
| --- | --- | --- | --- |
| 陪伴页轮播、右侧双入口、横幅 | GET /v1/discovery/layout | slots 数组，含 slot、title、imageUrl、action、targetId、position。按展示窗口过滤，action 用白名单 | 新增 placements |
| 实名、头像框、徽章、相册和声音 | GET /v1/profiles/{id}/showcase | avatarUrl、frameUrl、badges、photos、voiceDurationMs，缺图数组为空。列表页需批量返回摘要，避免逐卡请求 | 新增 profile_media、profile_badges |
| 推荐、活跃、新人、附近、技能栏与六组筛选 | GET /v1/discovery/profiles?tab=精选&role=陪伴师&gender=女生&limit=20 | 另支持 ageMin、ageMax、skill、priceMin、priceMax、tone、cursor。返回 items 和 nextCursor，过滤后分页 | profiles、profile_labels |
| 广场顶部心意头条与话题栏 | GET /v1/square/highlights | headline 可为空，附可见期限、摘要和 topics 数组 | 新增 featured_moments、topics |
| 广场图文动态、互动、发布 | POST /v1/moments | 输入 text、mediaIds、topicIds，输出 id、moderationStatus。只接受本人已上传素材，审核通过才进入公开列表 | moments 扩展审核状态，新增 moment_media、moment_topics |
| 消息未读角标 | PUT /v1/conversations/{id}/read | 输入 lastReadMessageId，输出 unreadCount。消息须属于该对话，游标只前进 | 新增 conversation_reads |
| 房间收藏 | PUT 或 DELETE /v1/rooms/{id}/favorite | 按登录人写入或移除，重复操作返回当前 favorite 状态 | room_favorites |
| 关注、粉丝、好友在玩 | PUT 或 DELETE /v1/profiles/{id}/follow | 返回 following、mutual，禁止自关注，目标必须存在 | follows |
| 我的页资料编辑 | PATCH /v1/me | 仅允许本人更新 name、bio、city 等白名单字段，审核标记和价格单独管理 | profiles |

## 后续表的键与归属

| 计划新增表 | 建议主键和外键 | 核心字段 |
| --- | --- | --- |
| placements | id 主键，按 slot、position 取展示顺序 | title、image_url、action、target_id、starts_at、ends_at |
| profile_media | id 主键，user_id → profiles.user_id | kind、url、position、duration_ms、review_state |
| profile_badges | user_id + badge_key，user_id → profiles.user_id | label、image_url、expires_at |
| featured_moments | id 主键，moment_id → moments.id | starts_at、ends_at、priority |
| topics | id 主键，name 唯一 | name、display_order |
| moment_media | moment_id + position，moment_id → moments.id，media_id → profile_media.id | media_id、width、height |
| moment_topics | moment_id + topic_id，分别引用 moments 和 topics | 反向索引支持按话题拉取 |
| conversation_reads | member_a + member_b + reader_id，前两列引用 conversations | reader_id 只能是成员之一，last_read_message_id 需与会话复合校验 |

资料页图片和动态图片若共用 profile_media，应按用途及审核状态分别授权。列表接口不能把私密媒体或审核中的原图透出。读取游标若采用复合外键，需给 messages 补上 (member_a, member_b, id) 唯一约束。

## 需要先明确的业务决策

1. 原版引导存在密码登录和四格验证码。Flutter 和 OpenAPI 使用四位短信码。密码页仅演示本地账号，复用 Mock 会话，没有真实的密码认证接口。需要先定下注册补档、密码找回、设备验证和短信供应商流程。
2. 客户端仅显示金币单价。实际订单、接单、通话计时与退款规则还没有实测依据，暂不设计扣款接口。礼物、钱包与订单不能根据界面金额直接记账。
3. 房间仅浏览大厅。进房凭证、席位分配、踢出、断线重连和游戏状态依赖实时服务的选型，当前 room_presence 只提供在房人数与关系投影。
4. 文字私聊未验证原版投递和已读逻辑。若改用第三方 IM，应先确定权威消息 ID、去重和离线同步的归属，再决定是否保留自建消息表。
