-- 同一开发连接中先运行 schema.sql，再运行本文件。视图与 PREPARE 只在当前连接可见。
-- 服务端移植时按注释绑定参数。所有 viewer / sender 来自鉴权。列表查询逐行返回 item，由应用包装成 {"items": [...]}。
SET search_path = huaxuan, pg_catalog;
SET TIME ZONE 'UTC';

-- sendSms(phone_key, challenge_id, code_mac)。未返回行时拒绝重发并返回 429。
PREPARE send_sms(bytea,public_id,bytea) AS
INSERT INTO sms_challenges(phone_key,challenge_id,code_mac,resend_at,expires_at)
VALUES ($1,$2,$3,now()+interval '60 seconds',now()+interval '5 minutes')
ON CONFLICT (phone_key) DO UPDATE SET
  challenge_id=excluded.challenge_id, code_mac=excluded.code_mac, issued_at=now(),
  attempts=0, consumed_at=NULL, resend_at=excluded.resend_at, expires_at=excluded.expires_at
WHERE sms_challenges.resend_at <= now()
RETURNING 60 AS "retryAfterSeconds";

-- login 第一步。事务中先锁定同一挑战，由应用校验，再绑定服务端算出的结果，不能信任客户端传入布尔值。
PREPARE lock_sms(bytea) AS
SELECT challenge_id, code_mac FROM sms_challenges
 WHERE phone_key=$1 AND consumed_at IS NULL AND attempts<5 AND expires_at>clock_timestamp()
 FOR UPDATE;
PREPARE verify_sms(bytea,public_id,boolean) AS
UPDATE sms_challenges SET attempts=attempts+1, consumed_at=CASE WHEN $3 THEN clock_timestamp() END
 WHERE phone_key=$1 AND challenge_id=$2 AND consumed_at IS NULL AND attempts<5
   AND expires_at>clock_timestamp()
RETURNING consumed_at IS NOT NULL AS accepted;

-- login 第二步。仅 accepted=true 时执行。示例只允许已有且已建档的账号登录。
PREPARE login(bytea,bytea,timestamptz) AS
INSERT INTO auth_sessions(user_id,token_digest,expires_at)
SELECT a.id,$2,$3 FROM accounts a JOIN profiles p ON p.user_id=a.id
 WHERE a.phone_key=$1 AND a.disabled_at IS NULL
RETURNING user_id;
PREPARE authenticate(bytea) AS
SELECT s.user_id FROM auth_sessions s JOIN accounts a ON a.id=s.user_id
 WHERE token_digest=$1 AND revoked_at IS NULL AND expires_at>now() AND disabled_at IS NULL;
PREPARE logout(bytea) AS
UPDATE auth_sessions SET revoked_at=now() WHERE token_digest=$1 AND revoked_at IS NULL
RETURNING true AS ok;

-- 在临时视图里只构建公开字段。nearby 是相对于访问者的计算结果。
CREATE TEMP VIEW public_profiles AS
SELECT p.user_id, p.city, p.rank_score, p.display_name,
  jsonb_build_object(
    'id',p.user_id,'name',p.display_name,'avatar',p.avatar,'bio',p.bio,
    'gender',p.gender,'role',p.role,'age',p.age,'city',p.city,'tone',p.tone,
    'voiceUrl',p.voice_url,'verified',p.verified,'coinsPerMinute',p.coins_per_minute,
    'tags',coalesce(l.tags,'[]'::jsonb),'skills',coalesce(l.skills,'[]'::jsonb),
    'online',coalesce(p.last_seen_at>now()-interval '2 minutes',false),
    'newcomer',a.created_at>now()-interval '7 days') AS payload
FROM profiles p JOIN accounts a ON a.id=p.user_id
LEFT JOIN LATERAL (
  SELECT jsonb_agg(label ORDER BY position) FILTER(WHERE kind='tag') AS tags,
         jsonb_agg(label ORDER BY position) FILTER(WHERE kind='skill') AS skills
  FROM profile_labels WHERE user_id=p.user_id
) l ON true
WHERE a.disabled_at IS NULL;

-- getMe(viewer) 和 getProfile(viewer, target) 共用。本人 nearby=false。
PREPARE get_profile(public_id,public_id) AS
SELECT p.payload || jsonb_build_object('nearby',p.user_id<>v.user_id AND p.city<>'' AND p.city=v.city) AS item
FROM public_profiles p JOIN profiles v ON v.user_id=$1 WHERE p.user_id=$2;

-- findProfiles(viewer, q) 字面子串搜索，百分号与下划线没有通配符含义。
PREPARE find_profiles(public_id,text) AS
SELECT p.payload || jsonb_build_object('nearby',p.city<>'' AND p.city=v.city) AS item
FROM public_profiles p JOIN profiles v ON v.user_id=$1
CROSS JOIN (SELECT lower(btrim(coalesce($2,''))) AS term) q
WHERE p.user_id<>$1 AND (q.term='' OR strpos(lower(p.user_id::text),q.term)>0
  OR strpos(lower(p.display_name),q.term)>0 OR EXISTS (
    SELECT 1 FROM profile_labels l WHERE l.user_id=p.user_id AND l.kind='tag'
      AND strpos(lower(l.label),q.term)>0))
ORDER BY p.rank_score DESC,p.user_id;

-- listRooms(viewer)。只计算未过期的成员，互关好友必须仍在房中。
PREPARE list_rooms(public_id) AS
SELECT jsonb_build_object('id',r.id,'title',r.title,'category',r.category,'avatar',r.avatar,
  'popularity',r.popularity,'playing',r.playing,'owned',r.owner_id=$1,
  'favorite',EXISTS(SELECT 1 FROM room_favorites f WHERE f.room_id=r.id AND f.user_id=$1),
  'participants',live.n,'friends',coalesce(live.has_friend,false)) AS item
FROM rooms r CROSS JOIN LATERAL (
  SELECT count(*) AS n, bool_or(EXISTS(
    SELECT 1 FROM follows f JOIN follows b ON b.follower_id=f.target_id AND b.target_id=f.follower_id
    WHERE f.follower_id=$1 AND f.target_id=x.user_id
  )) AS has_friend
  FROM room_presence x WHERE x.room_id=r.id AND x.valid_until>now()
) live WHERE r.closed_at IS NULL ORDER BY r.rank_score DESC,r.id;

-- listMoments(viewer)
PREPARE list_moments(public_id) AS
SELECT jsonb_build_object('id',m.id,'text',m.body,'createdAt',m.created_at,
  'author',p.payload || jsonb_build_object('nearby',p.user_id<>v.user_id AND p.city<>'' AND p.city=v.city)) AS item
FROM moments m JOIN public_profiles p ON p.user_id=m.author_id JOIN profiles v ON v.user_id=$1
WHERE m.removed_at IS NULL AND m.moderation='approved' ORDER BY m.created_at DESC,m.id DESC;

-- sendMessage(sender, peer, new_id, trimmed_text)。同一事务执行 ensure_thread 和 send_message。
PREPARE ensure_thread(public_id,public_id) AS
INSERT INTO conversations(member_a,member_b)
SELECT least($1,$2),greatest($1,$2) FROM public_profiles WHERE user_id=$2 AND $1<>$2
ON CONFLICT DO NOTHING;
PREPARE send_message(public_id,public_id,public_id,text) AS
INSERT INTO messages(sender_id,recipient_id,id,body)
SELECT $1,$2,$3,$4 FROM public_profiles WHERE user_id=$2 AND $1<>$2
  AND NOT EXISTS (SELECT FROM contact_settings WHERE blocked AND
    ((user_id=$1 AND peer_id=$2) OR (user_id=$2 AND peer_id=$1)))
RETURNING jsonb_build_object('id',id,'senderId',sender_id,'text',body,'sentAt',sent_at) AS item;

CREATE TEMP VIEW public_messages AS
SELECT m.member_a,m.member_b,m.id,m.sent_at,m.seq,m.sender_id,m.recipient_id,
  jsonb_strip_nulls(jsonb_build_object('id',m.id,'senderId',sender_id,'text',body,'sentAt',sent_at,
  'type',m.kind,'mediaId',m.media_id,'durationSeconds',(a.duration_ms+999)/1000)) AS payload
FROM messages m LEFT JOIN media_assets a ON a.id=m.media_id;
CREATE TEMP VIEW visible_messages AS
SELECT m.*,u.viewer,s.pinned_at,(m.recipient_id=u.viewer AND m.seq>coalesce(r.seq,0)) AS unread
FROM public_messages m CROSS JOIN LATERAL (VALUES(m.member_a),(m.member_b)) u(viewer)
LEFT JOIN conversation_state s ON (s.member_a,s.member_b,s.user_id)=(m.member_a,m.member_b,u.viewer)
LEFT JOIN messages h ON h.id=s.hidden_through
LEFT JOIN messages r ON r.id=s.read_id
WHERE m.seq>coalesce(h.seq,0)
  AND NOT EXISTS (SELECT FROM hidden_messages x WHERE x.user_id=u.viewer AND x.message_id=m.id);
-- listMessages(viewer, peer)。先检查对方是否存在。没有会话时为零行。
PREPARE list_messages(public_id,public_id) AS
SELECT payload AS item FROM visible_messages
WHERE viewer=$1 AND member_a=least($1,$2) AND member_b=greatest($1,$2) ORDER BY seq;

-- listConversations(viewer)。从消息索引取最后一条，无需冗余维护 last_message_id。
PREPARE list_conversations(public_id) AS
SELECT jsonb_build_object('peer',p.payload || jsonb_build_object('nearby',p.city<>'' AND p.city=v.city),
  'lastMessage',last_msg.payload,'unreadCount',last_msg.unread_count,'pinned',last_msg.pinned_at IS NOT NULL) AS item
FROM conversations c JOIN profiles v ON v.user_id=$1
JOIN public_profiles p ON p.user_id=CASE WHEN c.member_a=$1 THEN c.member_b ELSE c.member_a END
CROSS JOIN LATERAL (
  SELECT payload,seq,pinned_at,count(*) FILTER (WHERE unread) OVER () AS unread_count FROM visible_messages m
  WHERE viewer=$1 AND m.member_a=c.member_a AND m.member_b=c.member_b ORDER BY seq DESC LIMIT 1
) last_msg
WHERE c.member_a=$1 OR c.member_b=$1 ORDER BY last_msg.pinned_at DESC NULLS LAST,last_msg.seq DESC;

-- publishMatch(viewer, new_id, type, requirement)
PREPARE publish_match(public_id,public_id,text,text) AS
INSERT INTO match_requests(requester_id,id,kind,requirement,deadline_at)
VALUES ($1,$2,$3,$4,now()+interval '30 seconds')
RETURNING jsonb_build_object('id',id,'status',status,'candidates','[]'::jsonb) AS item;

-- 后台任务。只有 waiting 可提交结果。超时传空数组，迟到结果同样按无人匹配处理。
PREPARE finish_match(public_id,public_id[]) AS
WITH won AS (
  UPDATE match_requests SET status='ready',finished_at=clock_timestamp()
  WHERE id=$1 AND status='waiting' RETURNING id,requester_id,finished_at,deadline_at
)
INSERT INTO match_candidates(request_id,requester_id,candidate_id,position)
SELECT w.id,w.requester_id,x.uid,min(x.ord)-1 FROM won w
CROSS JOIN unnest($2) WITH ORDINALITY x(uid,ord)
JOIN public_profiles p ON p.user_id=x.uid
WHERE w.finished_at<=w.deadline_at AND x.uid<>w.requester_id
GROUP BY w.id,w.requester_id,x.uid;

-- getMatch(viewer, task_id)。不推进状态。零行返回 404。
PREPARE get_match(public_id,public_id) AS
SELECT jsonb_build_object('id',r.id,'status',r.status,'candidates',coalesce((
  SELECT jsonb_agg(p.payload || jsonb_build_object('nearby',p.city<>'' AND p.city=v.city) ORDER BY c.position)
  FROM match_candidates c JOIN public_profiles p ON p.user_id=c.candidate_id
  WHERE c.request_id=r.id AND r.status='ready'
),'[]'::jsonb)) AS item
FROM match_requests r JOIN profiles v ON v.user_id=$1 WHERE r.id=$2 AND r.requester_id=$1;

-- cancelMatch(viewer, task_id)。先锁任务，再以第二条语句清理候选，重复取消成功。
PREPARE cancel_match(public_id,public_id) AS
UPDATE match_requests SET status='cancelled',
  finished_at=CASE WHEN status='cancelled' THEN finished_at ELSE clock_timestamp() END
WHERE requester_id=$1 AND id=$2 RETURNING true AS ok;
PREPARE clear_candidates(public_id,public_id) AS
DELETE FROM match_candidates WHERE requester_id=$1 AND request_id=$2;

-- markRead(viewer, peer, message)。先校验游标属于可见会话。旧游标不会回退。
PREPARE mark_read(public_id,public_id,public_id) AS
INSERT INTO conversation_state(member_a,member_b,user_id,read_id)
SELECT member_a,member_b,$1,id FROM visible_messages
WHERE viewer=$1 AND member_a=least($1,$2) AND member_b=greatest($1,$2) AND id=$3
ON CONFLICT (member_a,member_b,user_id) DO UPDATE SET read_id=excluded.read_id
WHERE conversation_state.read_id IS NULL OR
 (SELECT seq FROM messages WHERE id=conversation_state.read_id)<(SELECT seq FROM messages WHERE id=excluded.read_id);
PREPARE unread_total(public_id) AS
SELECT jsonb_build_object('privateCount',(SELECT count(*) FROM visible_messages WHERE viewer=$1 AND unread),
  'systemCount',count(*) FILTER (WHERE channel='system'),'squareCount',count(*) FILTER (WHERE channel='square')) AS item
FROM notifications WHERE user_id=$1 AND read_at IS NULL AND hidden_at IS NULL;
PREPARE hide_message(public_id,public_id,public_id) AS
INSERT INTO hidden_messages(member_a,member_b,message_id,user_id)
SELECT member_a,member_b,id,$1 FROM messages
WHERE id=$3 AND member_a=least($1,$2) AND member_b=greatest($1,$2)
ON CONFLICT DO NOTHING;
PREPARE hide_threads(public_id,public_id[]) AS
INSERT INTO conversation_state(member_a,member_b,user_id,hidden_through)
SELECT DISTINCT ON (member_a,member_b) member_a,member_b,$1,id FROM messages
WHERE (member_a=$1 AND member_b=ANY($2)) OR (member_b=$1 AND member_a=ANY($2))
ORDER BY member_a,member_b,seq DESC
ON CONFLICT (member_a,member_b,user_id) DO UPDATE SET pinned_at=NULL,
  hidden_through=CASE WHEN (SELECT seq FROM messages WHERE id=conversation_state.hidden_through)>
    (SELECT seq FROM messages WHERE id=excluded.hidden_through)
    THEN conversation_state.hidden_through ELSE excluded.hidden_through END;
-- 发送附件 (sender,peer,message_id,media_id,kind,client_id)，先锁定会话并校验接收者。
PREPARE send_media(public_id,public_id,public_id,public_id,text,public_id) AS
INSERT INTO messages(sender_id,recipient_id,id,media_id,kind,client_id,body)
SELECT $1,$2,$3,a.id,a.kind,$6,CASE a.kind WHEN 'image' THEN '[图片]' ELSE '[语音]' END
FROM media_assets a JOIN public_profiles p ON p.user_id=$2
WHERE a.id=$4 AND a.owner_id=$1 AND a.status='ready' AND a.purpose='chat' AND a.kind=$5
  AND (a.kind='image' OR (a.kind='voice' AND a.duration_ms BETWEEN 1 AND 60000))
  AND NOT EXISTS (SELECT FROM contact_settings WHERE blocked AND
    ((user_id=$1 AND peer_id=$2) OR (user_id=$2 AND peer_id=$1)))
RETURNING id;
-- 预先核验席位权限。更新影响零行时返回 409，唯一冲突同样处理。
PREPARE claim_seat(public_id,public_id,smallint,bigint) AS
UPDATE room_seats s SET user_id=$1,revision=revision+1,mic_on=false
FROM room_presence p JOIN rooms r ON r.id=p.room_id
WHERE p.room_id=$2 AND p.user_id=$1 AND p.valid_until>clock_timestamp() AND r.closed_at IS NULL
AND s.room_id=$2 AND s.seat=$3 AND s.revision=$4 AND NOT s.locked AND s.user_id IS NULL
AND ($3<>0 OR r.owner_id=$1) RETURNING s.revision;
