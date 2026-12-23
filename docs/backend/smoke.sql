-- 在已加载 queries.sql 的空白开发连接中运行。只构造合成数据，最后全部回滚。
BEGIN;
INSERT INTO accounts(id,phone_key) VALUES
 ('u1',decode(repeat('01',32),'hex')),('u2',decode(repeat('02',32),'hex')),
 ('u3',decode(repeat('03',32),'hex'));
INSERT INTO profiles(user_id,display_name,avatar,gender,role,age,city,last_seen_at) VALUES
 ('u1','测试甲',1,'女生','消费用户',27,'A',now()),
 ('u2','测试乙',2,'男生','陪伴师',28,'A',now()),
 ('u3','测试丙',3,'女生','陪伴师',29,'B',NULL);
INSERT INTO profile_labels VALUES ('u2','tag','听歌',0),('u2','skill','全能点唱',0);
INSERT INTO rooms(id,owner_id,title,category,avatar) VALUES ('rm','u2','测试房','一起K歌',1);
INSERT INTO follows(follower_id,target_id) VALUES ('u1','u2'),('u2','u1');
INSERT INTO room_favorites(room_id,user_id) VALUES ('rm','u1');
INSERT INTO room_presence VALUES ('rm','u2',now()+interval '10 minutes'),('rm','u3',now()-interval '1 minute');
INSERT INTO moments(id,author_id,body,moderation) VALUES ('p1','u2','动态','approved');

-- 断言首行 JSON 包含预期字段，或零行。只在本次测试使用固定字符串。
CREATE FUNCTION pg_temp.expect_item(stmt text, expected jsonb)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual jsonb;
BEGIN
  EXECUTE 'EXECUTE ' || stmt INTO actual;
  IF (expected IS NULL AND actual IS NOT NULL)
      OR (expected IS NOT NULL AND (actual IS NULL OR NOT (actual @> expected))) THEN
    RAISE EXCEPTION '% expected %, got %',stmt,expected,actual;
  END IF;
END $$;

DO $$
DECLARE
  phone bytea := decode(repeat('01',32),'hex');
  digest bytea := decode(repeat('11',32),'hex');
  ok boolean;
  who text;
  delay integer;
BEGIN
  EXECUTE format('EXECUTE send_sms(%L,''c1'',%L)',phone,digest) INTO delay;
  IF delay IS DISTINCT FROM 60 THEN RAISE EXCEPTION 'send sms'; END IF;
  EXECUTE format('EXECUTE send_sms(%L,''c2'',%L)',phone,digest) INTO delay;
  IF delay IS NOT NULL THEN RAISE EXCEPTION 'sms cooldown'; END IF;
  EXECUTE format('EXECUTE lock_sms(%L)',phone) INTO who;
  IF who IS DISTINCT FROM 'c1' THEN RAISE EXCEPTION 'challenge missing'; END IF;
  EXECUTE format('EXECUTE verify_sms(%L,''c1'',false)',phone) INTO ok;
  IF ok IS DISTINCT FROM false THEN RAISE EXCEPTION 'bad code'; END IF;
  EXECUTE format('EXECUTE verify_sms(%L,''c1'',true)',phone) INTO ok;
  IF ok IS DISTINCT FROM true THEN RAISE EXCEPTION 'valid code'; END IF;
  EXECUTE format('EXECUTE verify_sms(%L,''c1'',true)',phone) INTO ok;
  IF ok IS NOT NULL THEN RAISE EXCEPTION 'sms replay'; END IF;
  EXECUTE format('EXECUTE login(%L,%L,now()+interval ''1 hour'')',phone,digest) INTO who;
  IF who IS DISTINCT FROM 'u1' THEN RAISE EXCEPTION 'wrong login'; END IF;
  EXECUTE format('EXECUTE authenticate(%L)',digest) INTO who;
  IF who IS DISTINCT FROM 'u1' THEN RAISE EXCEPTION 'session missing'; END IF;
  EXECUTE format('EXECUTE logout(%L)',digest) INTO ok;
  EXECUTE format('EXECUTE authenticate(%L)',digest) INTO who;
  IF who IS NOT NULL THEN RAISE EXCEPTION 'revoked token'; END IF;
END $$;

SELECT pg_temp.expect_item('get_profile(''u1'',''u1'')','{"id":"u1","nearby":false,"skills":[],"tags":[]}');
SELECT pg_temp.expect_item('find_profiles(''u1'',''听歌'')','{"id":"u2","nearby":true,"skills":["全能点唱"]}');
SELECT pg_temp.expect_item('find_profiles(''u1'',''U1'')',NULL);
SELECT pg_temp.expect_item('list_rooms(''u1'')','{"participants":1,"favorite":true,"friends":true,"owned":false}');
SELECT pg_temp.expect_item('list_rooms(''u2'')','{"participants":1,"favorite":false,"friends":false,"owned":true}');
SELECT pg_temp.expect_item('list_moments(''u1'')','{"id":"p1","author":{"id":"u2","nearby":true}}');

EXECUTE ensure_thread('u1','u2');
EXECUTE ensure_thread('u2','u1');
EXECUTE send_message('u1','u2','m1','你好');
EXECUTE send_message('u2','u1','m2','晚上好');
SELECT pg_temp.expect_item('list_messages(''u2'',''u1'')','{"id":"m1","senderId":"u1"}');
SELECT pg_temp.expect_item('list_conversations(''u1'')','{"peer":{"id":"u2"},"lastMessage":{"id":"m2"}}');
SELECT pg_temp.expect_item('list_conversations(''u3'')',NULL);
SELECT pg_temp.expect_item('list_messages(''u3'',''u2'')',NULL);

EXECUTE publish_match('u1','r1','听歌','');
SELECT pg_temp.expect_item('get_match(''u2'',''r1'')',NULL);
SELECT pg_temp.expect_item('get_match(''u1'',''r1'')','{"status":"waiting","candidates":[]}');
EXECUTE finish_match('r1',ARRAY['u2','u1','u2']::public_id[]);
SELECT pg_temp.expect_item('get_match(''u1'',''r1'')','{"status":"ready","candidates":[{"id":"u2"}]}');
EXECUTE cancel_match('u3','r1');
SELECT pg_temp.expect_item('get_match(''u1'',''r1'')','{"status":"ready"}');
EXECUTE cancel_match('u1','r1');
EXECUTE clear_candidates('u1','r1');
EXECUTE cancel_match('u1','r1');
EXECUTE clear_candidates('u1','r1');
EXECUTE finish_match('r1',ARRAY['u3']::public_id[]);
SELECT pg_temp.expect_item('get_match(''u1'',''r1'')','{"status":"cancelled","candidates":[]}');
EXECUTE publish_match('u2','r2','聊天','');
UPDATE match_requests SET created_at=now()-interval '2 min',deadline_at=now()-interval '1 min' WHERE id='r2';
EXECUTE finish_match('r2',ARRAY['u1']::public_id[]);
SELECT pg_temp.expect_item('get_match(''u2'',''r2'')','{"status":"ready","candidates":[]}');

DO $$
BEGIN
  IF (SELECT count(*) FROM conversations)<>1 OR (SELECT count(*) FROM messages)<>2
    OR EXISTS (SELECT FROM match_candidates) THEN RAISE EXCEPTION 'row count'; END IF;
  BEGIN
    INSERT INTO room_presence VALUES ('rm','u2',now());
    RAISE EXCEPTION 'duplicate room presence';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;
  BEGIN
    INSERT INTO messages(id,sender_id,recipient_id,body) VALUES ('m3','u3','u1','invalid');
    RAISE EXCEPTION 'missing conversation';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;
  BEGIN
    INSERT INTO messages(id,sender_id,recipient_id,body) VALUES ('m4','u2','u1','   ');
    RAISE EXCEPTION 'blank message';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;
ROLLBACK;
