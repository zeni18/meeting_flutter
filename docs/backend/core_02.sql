-- 花选 Flutter 0.2.0 · PostgreSQL 16+ · 仅用于空库首次建模
-- 整个脚本在同一事务内执行，已存在同名 schema 时失败，不覆盖现有数据。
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
COMMIT;
