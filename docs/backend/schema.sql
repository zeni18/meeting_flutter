-- 花选 0.3 · PostgreSQL 16+ · 空库安装。由 core_02.sql 与 upgrade_03.sql 生成。
BEGIN;
CREATE SCHEMA huaxuan;
SET LOCAL search_path = huaxuan, pg_catalog;

-- 由服务端分配的短字符串，兼容 u1、room2 和 UUID。按 C 排序固定私聊双方顺序。
CREATE DOMAIN public_id AS text COLLATE "C"
  CHECK (VALUE ~ '^[A-Za-z0-9_-]{1,64}$');

CREATE TABLE accounts (
  id public_id PRIMARY KEY,
  phone_key bytea NOT NULL UNIQUE CHECK (octet_length(phone_key) = 32),
  created_at timestamptz NOT NULL DEFAULT now(),
  disabled_at timestamptz
);

-- 一个手机号最多保留一条当前挑战。手机号可以尚未注册，不依赖 accounts。
CREATE TABLE sms_challenges (
  phone_key bytea PRIMARY KEY CHECK (octet_length(phone_key) = 32),
  challenge_id public_id NOT NULL UNIQUE,
  code_mac bytea NOT NULL CHECK (octet_length(code_mac) = 32),
  attempts smallint NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 5),
  issued_at timestamptz NOT NULL DEFAULT now(),
  resend_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  consumed_at timestamptz,
  CHECK (issued_at < resend_at AND resend_at <= expires_at)
);
CREATE INDEX sms_expire_idx ON sms_challenges (expires_at);

CREATE TABLE auth_sessions (
  token_digest bytea PRIMARY KEY CHECK (octet_length(token_digest) = 32),
  user_id public_id NOT NULL REFERENCES accounts(id),
  issued_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL CHECK (expires_at > issued_at),
  revoked_at timestamptz
);
CREATE INDEX session_user_idx ON auth_sessions (user_id, expires_at) WHERE revoked_at IS NULL;

CREATE TABLE profiles (
  user_id public_id PRIMARY KEY REFERENCES accounts(id),
  display_name varchar(48) NOT NULL CHECK (btrim(display_name) <> ''),
  avatar smallint NOT NULL CHECK (avatar BETWEEN 1 AND 7),
  bio varchar(500) NOT NULL DEFAULT '',
  gender text NOT NULL CHECK (gender IN ('女生', '男生')),
  role text NOT NULL CHECK (role IN ('消费用户', '陪伴师')),
  age smallint NOT NULL CHECK (age BETWEEN 0 AND 150),
  city varchar(64) NOT NULL DEFAULT '',
  tone varchar(32) NOT NULL DEFAULT '',
  coins_per_minute integer NOT NULL DEFAULT 0 CHECK (coins_per_minute >= 0),
  voice_url text NOT NULL DEFAULT '' CHECK (voice_url = '' OR voice_url LIKE 'https://%'),
  verified boolean NOT NULL DEFAULT false,
  last_seen_at timestamptz,
  rank_score integer NOT NULL DEFAULT 0
);
CREATE INDEX profiles_rank_idx ON profiles (rank_score DESC, user_id);

CREATE TABLE profile_labels (
  user_id public_id NOT NULL REFERENCES profiles(user_id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('tag', 'skill')),
  label varchar(40) NOT NULL CHECK (btrim(label) <> ''),
  position smallint NOT NULL CHECK (position >= 0),
  PRIMARY KEY (user_id, kind, label),
  UNIQUE (user_id, kind, position)
);
CREATE INDEX labels_search_idx ON profile_labels (kind, label, user_id);

CREATE TABLE follows (
  follower_id public_id NOT NULL REFERENCES profiles(user_id),
  target_id public_id NOT NULL REFERENCES profiles(user_id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (follower_id, target_id),
  CHECK (follower_id <> target_id)
);
CREATE INDEX follows_reverse_idx ON follows (target_id, follower_id);

CREATE TABLE rooms (
  id public_id PRIMARY KEY,
  owner_id public_id NOT NULL REFERENCES profiles(user_id),
  title varchar(80) NOT NULL CHECK (btrim(title) <> ''),
  category varchar(40) NOT NULL,
  avatar smallint NOT NULL CHECK (avatar BETWEEN 1 AND 7),
  popularity integer NOT NULL DEFAULT 0 CHECK (popularity >= 0),
  playing boolean NOT NULL DEFAULT false,
  rank_score integer NOT NULL DEFAULT 0,
  closed_at timestamptz
);
CREATE INDEX rooms_lobby_idx ON rooms (rank_score DESC, id) WHERE closed_at IS NULL;
CREATE INDEX rooms_owner_idx ON rooms (owner_id);

CREATE TABLE room_favorites (
  room_id public_id NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (room_id, user_id)
);
CREATE INDEX favorites_user_idx ON room_favorites (user_id, room_id);

CREATE TABLE room_presence (
  room_id public_id NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  valid_until timestamptz NOT NULL,
  PRIMARY KEY (room_id, user_id)
);
CREATE INDEX presence_expiry_idx ON room_presence (valid_until);
CREATE INDEX presence_user_idx ON room_presence (user_id, room_id);

CREATE TABLE moments (
  id public_id PRIMARY KEY,
  author_id public_id NOT NULL REFERENCES profiles(user_id),
  body text NOT NULL CHECK (btrim(body) <> ''),
  created_at timestamptz NOT NULL DEFAULT now(),
  removed_at timestamptz
);
CREATE INDEX moments_feed_idx ON moments (created_at DESC, id DESC) WHERE removed_at IS NULL;
CREATE INDEX moments_author_idx ON moments (author_id, created_at DESC);

CREATE TABLE conversations (
  member_a public_id NOT NULL REFERENCES profiles(user_id),
  member_b public_id NOT NULL REFERENCES profiles(user_id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (member_a, member_b),
  CHECK (member_a < member_b)
);
CREATE INDEX conversations_b_idx ON conversations (member_b, member_a);

-- 收发人决定会话键。无法把第三人的消息写进已有两人会话。
CREATE TABLE messages (
  id public_id PRIMARY KEY,
  sender_id public_id NOT NULL,
  recipient_id public_id NOT NULL,
  member_a public_id GENERATED ALWAYS AS (LEAST(sender_id, recipient_id)) STORED,
  member_b public_id GENERATED ALWAYS AS (GREATEST(sender_id, recipient_id)) STORED,
  body varchar(500) NOT NULL CHECK (body ~ '[^[:space:]]'),
  sent_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  FOREIGN KEY (member_a, member_b) REFERENCES conversations(member_a, member_b)
);
CREATE INDEX messages_history_idx ON messages (member_a, member_b, sent_at DESC, id DESC);

CREATE TABLE match_requests (
  id public_id PRIMARY KEY,
  requester_id public_id NOT NULL REFERENCES profiles(user_id),
  kind text NOT NULL CHECK (kind IN ('聊天', '听歌')),
  requirement varchar(100) NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting','ready','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  deadline_at timestamptz NOT NULL CHECK (deadline_at > created_at),
  finished_at timestamptz,
  CHECK ((status = 'waiting') = (finished_at IS NULL)),
  UNIQUE (id, requester_id)
);
CREATE INDEX match_owner_idx ON match_requests (requester_id, created_at DESC);
CREATE INDEX match_due_idx ON match_requests (deadline_at) WHERE status = 'waiting';

CREATE TABLE match_candidates (
  request_id public_id NOT NULL,
  requester_id public_id NOT NULL,
  candidate_id public_id NOT NULL REFERENCES profiles(user_id),
  position smallint NOT NULL CHECK (position >= 0),
  FOREIGN KEY (request_id, requester_id) REFERENCES match_requests(id, requester_id) ON DELETE CASCADE,
  PRIMARY KEY (request_id, candidate_id),
  UNIQUE (request_id, position),
  CHECK (candidate_id <> requester_id)
);
CREATE INDEX candidates_user_idx ON match_candidates (candidate_id);
COMMENT ON TABLE accounts IS '用户账号';
COMMENT ON TABLE auth_sessions IS '登录会话';
COMMENT ON TABLE sms_challenges IS '短信验证码';
COMMENT ON TABLE profiles IS '用户资料';
COMMENT ON TABLE follows IS '用户关注关系';
COMMENT ON TABLE profile_labels IS '用户标签与技能';
COMMENT ON TABLE moments IS '广场动态';
COMMENT ON TABLE rooms IS '语音房间';
COMMENT ON TABLE room_presence IS '房间在线成员';
COMMENT ON TABLE room_favorites IS '房间收藏';
COMMENT ON TABLE conversations IS '双人私聊会话';
COMMENT ON TABLE messages IS '私聊消息';
COMMENT ON TABLE match_requests IS '陪伴匹配任务';
COMMENT ON TABLE match_candidates IS '匹配候选人';
SET LOCAL search_path = huaxuan, pg_catalog;

CREATE TABLE password_credentials (
  user_id public_id PRIMARY KEY REFERENCES accounts(id),
  password_hash text NOT NULL CHECK (length(password_hash) >= 32),
  changed_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE media_assets (
  id public_id PRIMARY KEY,
  owner_id public_id NOT NULL REFERENCES profiles(user_id),
  kind text NOT NULL CHECK (kind IN ('image','voice','video')),
  purpose text NOT NULL CHECK (purpose IN ('chat','profile','note','report','moment','reply')),
  object_key text NOT NULL UNIQUE,
  mime text NOT NULL,
  bytes bigint NOT NULL CHECK (bytes BETWEEN 1 AND 104857600),
  duration_ms integer CHECK (duration_ms BETWEEN 1 AND 86400000),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','ready','rejected','expired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status <> 'ready' OR kind='image' OR duration_ms IS NOT NULL),
  CHECK (purpose NOT IN ('chat','reply') OR kind='image' OR (kind='voice' AND duration_ms<=60000)),
  UNIQUE (owner_id,id),
  UNIQUE (owner_id,id,kind)
);
CREATE INDEX media_owner_idx ON media_assets(owner_id,purpose,created_at DESC);
CREATE TABLE profile_media (
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  slot text NOT NULL CHECK (slot IN ('avatar','album','voice')),
  position smallint NOT NULL CHECK (position BETWEEN 0 AND 8 AND (slot='album' OR position=0)),
  media_id public_id NOT NULL,
  PRIMARY KEY (user_id,slot,position),
  FOREIGN KEY (user_id,media_id) REFERENCES media_assets(owner_id,id)
);
CREATE TABLE profile_badges (
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  badge_key public_id NOT NULL,
  kind text NOT NULL CHECK (kind IN ('frame','badge','title')),
  label varchar(40) NOT NULL,
  image_url text NOT NULL CHECK (image_url LIKE 'https://%'),
  expires_at timestamptz,
  PRIMARY KEY (user_id,badge_key)
);
CREATE TABLE contact_settings (
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  peer_id public_id NOT NULL REFERENCES profiles(user_id),
  alias varchar(20) NOT NULL DEFAULT '',
  description varchar(200) NOT NULL DEFAULT '',
  photo_id public_id,
  blocked boolean NOT NULL DEFAULT false,
  PRIMARY KEY (user_id,peer_id),
  FOREIGN KEY (user_id,photo_id) REFERENCES media_assets(owner_id,id),
  CHECK (user_id <> peer_id)
);
CREATE INDEX blocked_peer_idx ON contact_settings(peer_id,user_id) WHERE blocked;
CREATE TABLE quick_replies (
  id public_id PRIMARY KEY,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  body varchar(60),
  voice_id public_id,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (user_id,voice_id) REFERENCES media_assets(owner_id,id),
  CHECK (num_nonnulls(body,voice_id)=1 AND (body IS NULL OR btrim(body)<>''))
);
CREATE INDEX replies_owner_idx ON quick_replies(user_id,created_at);

ALTER TABLE messages
  ADD COLUMN kind text NOT NULL DEFAULT 'text' CHECK (kind IN ('text','image','voice')),
  ADD COLUMN media_id public_id,
  ADD COLUMN client_id public_id,
  ADD COLUMN seq bigint,
  ADD UNIQUE (sender_id,client_id),
  ADD UNIQUE (member_a,member_b,id),
  ADD UNIQUE (seq),
  ADD CHECK ((kind='text')=(media_id IS NULL)),
  ADD FOREIGN KEY (sender_id,media_id,kind) REFERENCES media_assets(owner_id,id,kind);
-- 旧消息按原查询顺序编号，不依赖磁盘上的物理行顺序。
WITH numbered AS (SELECT id,row_number() OVER (ORDER BY sent_at,id) AS n FROM messages)
UPDATE messages m SET seq=n FROM numbered WHERE m.id=numbered.id;
ALTER TABLE messages ALTER COLUMN seq SET NOT NULL;
ALTER TABLE messages ALTER COLUMN seq ADD GENERATED ALWAYS AS IDENTITY;
SELECT setval(pg_get_serial_sequence('huaxuan.messages','seq'),coalesce(max(seq),0)+1,false) FROM messages;
CREATE INDEX messages_order_idx ON messages(member_a,member_b,seq DESC);
CREATE INDEX messages_unread_idx ON messages(recipient_id,sender_id,seq);
CREATE TABLE conversation_state (
  member_a public_id NOT NULL,
  member_b public_id NOT NULL,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  read_id public_id,
  hidden_through public_id,
  pinned_at timestamptz,
  PRIMARY KEY (member_a,member_b,user_id),
  CHECK (user_id IN (member_a,member_b)),
  FOREIGN KEY (member_a,member_b) REFERENCES conversations(member_a,member_b),
  FOREIGN KEY (member_a,member_b,read_id) REFERENCES messages(member_a,member_b,id),
  FOREIGN KEY (member_a,member_b,hidden_through) REFERENCES messages(member_a,member_b,id)
);
CREATE INDEX pinned_idx ON conversation_state(user_id,pinned_at DESC) WHERE pinned_at IS NOT NULL;
CREATE TABLE hidden_messages (
  member_a public_id NOT NULL,
  member_b public_id NOT NULL,
  message_id public_id NOT NULL,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  hidden_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id,message_id),
  CHECK (user_id IN (member_a,member_b)),
  FOREIGN KEY (member_a,member_b,message_id) REFERENCES messages(member_a,member_b,id)
);
CREATE TABLE notification_preferences (
  user_id public_id PRIMARY KEY REFERENCES profiles(user_id),
  enabled boolean NOT NULL DEFAULT false,
  gift boolean NOT NULL DEFAULT false,
  constellation boolean NOT NULL DEFAULT false,
  invitation boolean NOT NULL DEFAULT false,
  effects boolean NOT NULL DEFAULT false,
  sound boolean NOT NULL DEFAULT false,
  vibrate boolean NOT NULL DEFAULT false
);
CREATE TABLE notifications (
  id public_id PRIMARY KEY,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  channel text NOT NULL CHECK (channel IN ('system','square')),
  body varchar(500) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz,
  hidden_at timestamptz
);
CREATE INDEX notice_inbox_idx ON notifications(user_id,channel,created_at DESC,id DESC) WHERE hidden_at IS NULL;
CREATE TABLE reports (
  id public_id PRIMARY KEY,
  reporter_id public_id NOT NULL REFERENCES profiles(user_id),
  target_id public_id NOT NULL REFERENCES profiles(user_id),
  reason varchar(40) NOT NULL,
  description varchar(500) NOT NULL CHECK (length(btrim(description))>=10),
  evidence_id public_id,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','dismissed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (reporter_id,evidence_id) REFERENCES media_assets(owner_id,id),
  CHECK (reporter_id<>target_id)
);
CREATE INDEX reports_queue_idx ON reports(status,created_at);

CREATE TABLE relationship_requests (
  id public_id PRIMARY KEY,
  sender_id public_id NOT NULL REFERENCES profiles(user_id),
  peer_id public_id NOT NULL REFERENCES profiles(user_id),
  kind text NOT NULL CHECK (kind IN ('friend','close','cp')),
  state text NOT NULL DEFAULT 'pending' CHECK (state IN ('pending','accepted','rejected','expired','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL DEFAULT now()+interval '24 hours',
  CHECK (sender_id<>peer_id AND expires_at>created_at)
);
CREATE UNIQUE INDEX one_invite_idx ON relationship_requests(least(sender_id,peer_id),greatest(sender_id,peer_id)) WHERE state='pending';
CREATE INDEX invite_peer_idx ON relationship_requests(peer_id,state,created_at DESC);
CREATE TABLE relationships (
  id public_id PRIMARY KEY REFERENCES relationship_requests(id),
  member_a public_id NOT NULL REFERENCES profiles(user_id),
  member_b public_id NOT NULL REFERENCES profiles(user_id),
  kind text NOT NULL CHECK (kind IN ('friend','close','cp')),
  started_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (member_a<member_b AND (ended_at IS NULL OR ended_at>=started_at))
);
CREATE UNIQUE INDEX one_relation_idx ON relationships(member_a,member_b) WHERE ended_at IS NULL;
-- 两端共用同一个唯一空间，避免某用户同时作为两对 CP 的不同端。
CREATE TABLE cp_members (
  user_id public_id PRIMARY KEY REFERENCES profiles(user_id),
  relationship_id public_id NOT NULL REFERENCES relationships(id) ON DELETE CASCADE
);
CREATE FUNCTION sync_relationship() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT FROM relationship_requests r WHERE r.id=NEW.id
      AND r.state='accepted' AND r.kind=NEW.kind
      AND least(r.sender_id,r.peer_id)=NEW.member_a AND greatest(r.sender_id,r.peer_id)=NEW.member_b)
  THEN RAISE EXCEPTION 'relationship does not match accepted request' USING ERRCODE='23514'; END IF;
  DELETE FROM cp_members WHERE relationship_id=NEW.id;
  IF NEW.kind='cp' AND NEW.ended_at IS NULL THEN
    INSERT INTO cp_members VALUES (NEW.member_a,NEW.id),(NEW.member_b,NEW.id);
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER sync_cp AFTER INSERT OR UPDATE ON relationships FOR EACH ROW EXECUTE FUNCTION sync_relationship();
CREATE TABLE intimacy_events (
  source text NOT NULL CHECK (source IN ('message','call','seat','gift')),
  event_id public_id NOT NULL,
  member_a public_id NOT NULL REFERENCES profiles(user_id),
  member_b public_id NOT NULL REFERENCES profiles(user_id),
  points bigint NOT NULL CHECK (points>0),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (source,event_id,member_a,member_b),
  CHECK (member_a<member_b)
);
CREATE INDEX intimacy_recent_idx ON intimacy_events(member_a,member_b,occurred_at DESC);

CREATE TABLE topics (
  id public_id PRIMARY KEY,
  name varchar(40) NOT NULL UNIQUE,
  position integer NOT NULL DEFAULT 0
);
ALTER TABLE moments ADD COLUMN moderation text NOT NULL DEFAULT 'approved'
  CHECK (moderation IN ('pending','approved','rejected')), ADD UNIQUE (id,author_id);
ALTER TABLE moments ALTER COLUMN moderation SET DEFAULT 'pending';
CREATE TABLE moment_media (
  moment_id public_id NOT NULL,
  author_id public_id NOT NULL,
  position smallint NOT NULL CHECK (position BETWEEN 0 AND 8),
  media_id public_id NOT NULL,
  PRIMARY KEY (moment_id,position),
  FOREIGN KEY (moment_id,author_id) REFERENCES moments(id,author_id),
  FOREIGN KEY (author_id,media_id) REFERENCES media_assets(owner_id,id)
);
CREATE TABLE moment_topics (
  moment_id public_id NOT NULL REFERENCES moments(id),
  topic_id public_id NOT NULL REFERENCES topics(id),
  PRIMARY KEY (moment_id,topic_id)
);
CREATE INDEX topic_posts_idx ON moment_topics(topic_id,moment_id);
CREATE TABLE moment_likes (
  moment_id public_id NOT NULL REFERENCES moments(id),
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (moment_id,user_id)
);
CREATE TABLE featured_moments (
  moment_id public_id PRIMARY KEY REFERENCES moments(id),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL CHECK (ends_at>starts_at),
  priority integer NOT NULL DEFAULT 0
);
CREATE TABLE web_pages (
  slug public_id PRIMARY KEY,
  title varchar(80) NOT NULL,
  url text NOT NULL CHECK (url LIKE 'https://%'),
  presentation text NOT NULL CHECK (presentation IN ('full','sheet','titleBar')),
  revision integer NOT NULL CHECK (revision>0),
  enabled boolean NOT NULL DEFAULT false
);
CREATE TABLE placements (
  id public_id PRIMARY KEY,
  slot public_id NOT NULL,
  title varchar(80) NOT NULL,
  image_url text NOT NULL CHECK (image_url LIKE 'https://%'),
  page_slug public_id REFERENCES web_pages(slug),
  room_id public_id REFERENCES rooms(id),
  position smallint NOT NULL DEFAULT 0 CHECK (position>=0),
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL CHECK (ends_at>starts_at),
  CHECK (num_nonnulls(page_slug,room_id)=1)
);
CREATE INDEX placements_idx ON placements(slot,position,starts_at,ends_at);

ALTER TABLE room_presence ADD COLUMN session_id public_id,
  ADD COLUMN role text NOT NULL DEFAULT 'listener' CHECK (role IN ('host','moderator','listener')),
  ADD COLUMN muted boolean NOT NULL DEFAULT false;
CREATE TABLE room_seats (
  room_id public_id NOT NULL REFERENCES rooms(id),
  seat smallint NOT NULL CHECK (seat BETWEEN 0 AND 8),
  user_id public_id,
  locked boolean NOT NULL DEFAULT false,
  mic_on boolean NOT NULL DEFAULT false,
  revision bigint NOT NULL DEFAULT 0 CHECK (revision>=0),
  PRIMARY KEY (room_id,seat),
  UNIQUE (room_id,user_id),
  FOREIGN KEY (room_id,user_id) REFERENCES room_presence(room_id,user_id),
  CHECK (NOT locked OR user_id IS NULL),
  CHECK (NOT mic_on OR user_id IS NOT NULL)
);
CREATE TABLE seat_requests (
  id public_id PRIMARY KEY,
  room_id public_id NOT NULL,
  seat smallint NOT NULL,
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','rejected','cancelled','expired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (room_id,seat) REFERENCES room_seats(room_id,seat)
);
CREATE UNIQUE INDEX pending_seat_idx ON seat_requests(room_id,user_id) WHERE status='pending';
CREATE TABLE room_events (
  seq bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  room_id public_id NOT NULL REFERENCES rooms(id),
  actor_id public_id NOT NULL REFERENCES profiles(user_id),
  kind text NOT NULL CHECK (kind IN ('join','leave','seat','message','gift','mute','kick','close')),
  payload jsonb NOT NULL CHECK (jsonb_typeof(payload)='object'),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX room_events_idx ON room_events(room_id,seq);
CREATE TABLE service_orders (
  id public_id PRIMARY KEY,
  buyer_id public_id NOT NULL REFERENCES profiles(user_id),
  seller_id public_id NOT NULL REFERENCES profiles(user_id),
  service varchar(40) NOT NULL,
  rate integer NOT NULL CHECK (rate>=0),
  max_minutes integer NOT NULL CHECK (max_minutes BETWEEN 1 AND 180),
  status text NOT NULL CHECK (status IN ('pending','accepted','active','completed','cancelled','refunded')),
  charged bigint NOT NULL DEFAULT 0 CHECK (charged BETWEEN 0 AND rate::bigint*max_minutes),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (buyer_id<>seller_id)
);
CREATE INDEX order_buyer_idx ON service_orders(buyer_id,created_at DESC);
CREATE INDEX order_seller_idx ON service_orders(seller_id,created_at DESC);
CREATE TABLE calls (
  id public_id PRIMARY KEY,
  order_id public_id NOT NULL UNIQUE REFERENCES service_orders(id),
  channel public_id NOT NULL UNIQUE,
  state text NOT NULL CHECK (state IN ('ringing','connected','ended','declined','timeout')),
  started_at timestamptz,
  ended_at timestamptz,
  CHECK (state NOT IN ('connected','ended') OR started_at IS NOT NULL),
  CHECK ((state IN ('ended','declined','timeout'))=(ended_at IS NOT NULL)),
  CHECK (ended_at>=started_at)
);
CREATE TABLE wallets (
  user_id public_id PRIMARY KEY REFERENCES profiles(user_id),
  balance bigint NOT NULL DEFAULT 0 CHECK (balance>=0),
  reserved bigint NOT NULL DEFAULT 0 CHECK (reserved BETWEEN 0 AND balance),
  revision bigint NOT NULL DEFAULT 0 CHECK (revision>=0)
);
INSERT INTO wallets(user_id) SELECT user_id FROM profiles;
CREATE TABLE coin_packages (
  id public_id PRIMARY KEY,
  price_fen integer NOT NULL CHECK (price_fen>0),
  coins integer NOT NULL CHECK (coins>0),
  active boolean NOT NULL DEFAULT false
);
CREATE TABLE recharges (
  id public_id PRIMARY KEY,
  user_id public_id NOT NULL REFERENCES wallets(user_id),
  package_id public_id NOT NULL REFERENCES coin_packages(id),
  price_fen integer NOT NULL CHECK (price_fen>0),
  coins integer NOT NULL CHECK (coins>0),
  provider public_id NOT NULL,
  provider_ref varchar(128),
  status text NOT NULL CHECK (status IN ('pending','paid','closed','refunded')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider,provider_ref),
  UNIQUE (id,provider),
  CHECK (status NOT IN ('paid','refunded') OR provider_ref IS NOT NULL)
);
CREATE INDEX recharges_owner_idx ON recharges(user_id,created_at DESC);
CREATE TABLE payment_events (
  provider public_id NOT NULL,
  event_id varchar(128) NOT NULL,
  recharge_id public_id NOT NULL,
  kind text NOT NULL CHECK (kind IN ('paid','refunded')),
  received_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (provider,event_id),
  FOREIGN KEY (recharge_id,provider) REFERENCES recharges(id,provider),
  UNIQUE (recharge_id,kind)
);
CREATE TABLE gifts (
  id public_id PRIMARY KEY,
  title varchar(40) NOT NULL,
  image_url text NOT NULL CHECK (image_url LIKE 'https://%'),
  coins integer NOT NULL CHECK (coins>0),
  active boolean NOT NULL DEFAULT false
);
CREATE TABLE gift_sends (
  id public_id PRIMARY KEY,
  sender_id public_id NOT NULL REFERENCES wallets(user_id),
  gift_id public_id NOT NULL REFERENCES gifts(id),
  room_id public_id REFERENCES rooms(id),
  unit_coins integer NOT NULL CHECK (unit_coins>0),
  quantity integer NOT NULL CHECK (quantity BETWEEN 1 AND 999),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX gift_history_idx ON gift_sends(room_id,created_at DESC);
CREATE TABLE gift_recipients (
  send_id public_id NOT NULL REFERENCES gift_sends(id),
  user_id public_id NOT NULL REFERENCES profiles(user_id),
  PRIMARY KEY (send_id,user_id)
);
CREATE TABLE wallet_entries (
  id public_id PRIMARY KEY,
  user_id public_id NOT NULL REFERENCES wallets(user_id),
  delta bigint NOT NULL CHECK (delta<>0),
  balance_after bigint NOT NULL CHECK (balance_after>=0),
  kind text NOT NULL CHECK (kind IN ('recharge','chargeback','gift','order','refund')),
  recharge_id public_id REFERENCES recharges(id),
  send_id public_id REFERENCES gift_sends(id),
  order_id public_id REFERENCES service_orders(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (num_nonnulls(recharge_id,send_id,order_id)=1),
  CHECK ((kind IN ('recharge','chargeback'))=(recharge_id IS NOT NULL)),
  CHECK ((kind='gift')=(send_id IS NOT NULL)),
  CHECK ((delta>0)=(kind IN ('recharge','refund'))),
  UNIQUE (kind,recharge_id), UNIQUE (send_id), UNIQUE (kind,order_id)
);
CREATE INDEX ledger_idx ON wallet_entries(user_id,created_at DESC,id DESC);
CREATE FUNCTION post_wallet_entry() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE expected bigint;
BEGIN
  IF NEW.recharge_id IS NOT NULL THEN
    SELECT CASE WHEN NEW.kind='recharge' THEN coins ELSE -coins END INTO expected
    FROM recharges WHERE id=NEW.recharge_id AND user_id=NEW.user_id
      AND status=CASE WHEN NEW.kind='recharge' THEN 'paid' ELSE 'refunded' END;
  ELSIF NEW.send_id IS NOT NULL THEN
    SELECT -s.unit_coins::bigint*s.quantity*count(*) INTO expected
    FROM gift_sends s JOIN gift_recipients g ON s.id=g.send_id
    WHERE s.id=NEW.send_id AND s.sender_id=NEW.user_id GROUP BY s.id;
  ELSE
    SELECT CASE WHEN NEW.kind='order' THEN -charged ELSE charged END INTO expected
    FROM service_orders WHERE id=NEW.order_id AND buyer_id=NEW.user_id
      AND status=CASE WHEN NEW.kind='order' THEN 'completed' ELSE 'refunded' END;
  END IF;
  IF expected IS DISTINCT FROM NEW.delta THEN RAISE EXCEPTION 'wrong amount, owner or state' USING ERRCODE='23514'; END IF;
  IF NEW.kind IN ('refund','chargeback') AND NOT EXISTS (
    SELECT FROM wallet_entries WHERE user_id=NEW.user_id AND delta=-NEW.delta
      AND (order_id=NEW.order_id OR recharge_id=NEW.recharge_id)
  ) THEN RAISE EXCEPTION 'missing original entry' USING ERRCODE='23514'; END IF;
  UPDATE wallets SET balance=balance+NEW.delta, revision=revision+1
    WHERE user_id=NEW.user_id AND balance-reserved+NEW.delta>=0 AND balance+NEW.delta=NEW.balance_after;
  IF NOT FOUND THEN RAISE EXCEPTION 'insufficient or stale balance' USING ERRCODE='23514'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER post_entry AFTER INSERT ON wallet_entries FOR EACH ROW EXECUTE FUNCTION post_wallet_entry();
CREATE FUNCTION immutable_entry() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION 'ledger is append-only' USING ERRCODE='23514'; END $$;
CREATE TRIGGER keep_ledger BEFORE UPDATE OR DELETE ON wallet_entries FOR EACH ROW EXECUTE FUNCTION immutable_entry();
CREATE TABLE request_keys (
  user_id public_id NOT NULL REFERENCES accounts(id),
  operation public_id NOT NULL,
  request_id public_id NOT NULL,
  body_digest bytea NOT NULL CHECK (octet_length(body_digest)=32),
  resource_id public_id NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id,operation,request_id)
);

COMMENT ON TABLE password_credentials IS '账号密码凭据';
COMMENT ON TABLE media_assets IS '上传媒体';
COMMENT ON TABLE profile_media IS '主页媒体';
COMMENT ON TABLE profile_badges IS '头像框与徽章';
COMMENT ON TABLE contact_settings IS '备注及黑名单';
COMMENT ON TABLE quick_replies IS '快捷回复';
COMMENT ON TABLE conversation_state IS '会话偏好与已读游标';
COMMENT ON TABLE hidden_messages IS '个人隐藏消息';
COMMENT ON TABLE notification_preferences IS '通知开关';
COMMENT ON TABLE notifications IS '站内通知';
COMMENT ON TABLE reports IS '用户举报';
COMMENT ON TABLE relationship_requests IS '关系申请';
COMMENT ON TABLE relationships IS '亲密关系';
COMMENT ON TABLE cp_members IS '挚爱唯一席位';
COMMENT ON TABLE intimacy_events IS '陪伴值明细';
COMMENT ON TABLE topics IS '广场话题';
COMMENT ON TABLE moment_media IS '动态附件';
COMMENT ON TABLE moment_topics IS '动态话题';
COMMENT ON TABLE moment_likes IS '动态点赞';
COMMENT ON TABLE featured_moments IS '精选动态';
COMMENT ON TABLE web_pages IS 'H5页面配置';
COMMENT ON TABLE placements IS '运营推荐位';
COMMENT ON TABLE room_seats IS '房间麦位';
COMMENT ON TABLE seat_requests IS '上麦申请';
COMMENT ON TABLE room_events IS '房间事件与公屏';
COMMENT ON TABLE service_orders IS '服务订单';
COMMENT ON TABLE calls IS '语音通话';
COMMENT ON TABLE wallets IS '金币账户';
COMMENT ON TABLE coin_packages IS '充值套餐';
COMMENT ON TABLE recharges IS '充值订单';
COMMENT ON TABLE payment_events IS '支付回调去重';
COMMENT ON TABLE gifts IS '礼物目录';
COMMENT ON TABLE gift_sends IS '赠礼记录';
COMMENT ON TABLE gift_recipients IS '礼物接收人';
COMMENT ON TABLE wallet_entries IS '金币流水';
COMMENT ON TABLE request_keys IS '请求幂等记录';
COMMIT;
