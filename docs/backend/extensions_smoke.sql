-- 只在独立开发库运行，先加载 queries.sql。
BEGIN;
INSERT INTO accounts(id,phone_key) SELECT 'u'||i,decode(repeat('0'||i,32),'hex') FROM generate_series(1,3) i;
INSERT INTO profiles(user_id,display_name,gender,role,avatar,age)
SELECT id,id,'女生','陪伴师',1,25 FROM accounts;
CREATE FUNCTION pg_temp.reject_sql(stmt text,want text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE stmt;
  RAISE EXCEPTION 'expected failure %',stmt;
EXCEPTION WHEN OTHERS THEN
  IF SQLSTATE<>want THEN RAISE; END IF;
END $$;
EXECUTE ensure_thread('u1','u2');
EXECUTE ensure_thread('u1','u3');
EXECUTE send_message('u2','u1','m1','你好');
EXECUTE send_message('u2','u1','m2','晚上好');
EXECUTE send_message('u3','u1','m3','你好');
INSERT INTO media_assets(id,owner_id,kind,purpose,object_key,mime,bytes,duration_ms,status)
VALUES ('a','u2','voice','chat','audio/a','audio/mp4',2048,3000,'ready');
EXECUTE send_media('u2','u1','m4','a','voice','k1');
EXECUTE send_media('u1','u2','invalid','a','voice','k2');
SELECT pg_temp.reject_sql($q$INSERT INTO conversation_state VALUES ('u1','u2','u1','m3')$q$,'23503');
SELECT pg_temp.reject_sql($q$INSERT INTO conversation_state VALUES ('u1','u2','u3','m1')$q$,'23514');
EXECUTE mark_read('u1','u2','m2');
EXECUTE mark_read('u1','u2','m1');
INSERT INTO notifications(id,user_id,channel,body) VALUES ('n','u1','system','你好'),('s','u1','square','互动');
DO $$
DECLARE item jsonb;
BEGIN
  EXECUTE 'EXECUTE unread_total(''u1'')' INTO item;
  IF item IS DISTINCT FROM '{"privateCount":2,"systemCount":1,"squareCount":1}'::jsonb
    OR (SELECT count(*) FROM messages)<>4 THEN RAISE EXCEPTION 'unread or asset scope'; END IF;
END $$;
EXECUTE hide_message('u1','u2','m4');
EXECUTE hide_threads('u1',ARRAY['u2']::public_id[]);
EXECUTE send_message('u2','u1','m5','新消息');
INSERT INTO contact_settings(user_id,peer_id,blocked) VALUES ('u1','u2',true);
EXECUTE send_message('u2','u1','blocked','不可发送');
INSERT INTO rooms(id,owner_id,title,category,avatar) VALUES ('r','u1','房间','语音',1);
INSERT INTO room_presence(room_id,user_id,valid_until) SELECT 'r',user_id,now()+interval '1 minute' FROM profiles;
INSERT INTO room_seats(room_id,seat) VALUES ('r',0),('r',1),('r',2);
EXECUTE claim_seat('u2','r',1,0);
EXECUTE claim_seat('u3','r',1,0);
EXECUTE claim_seat('u3','r',0,0);
SELECT pg_temp.reject_sql($q$EXECUTE claim_seat('u2','r',2,0)$q$,'23505');
DO $$ BEGIN
  IF (SELECT count(*) FROM visible_messages WHERE viewer='u1' AND member_b='u2')<>1 OR
     (SELECT count(*) FROM visible_messages WHERE viewer='u2')<>4 OR
     (SELECT count(*) FROM room_seats WHERE user_id IS NOT NULL)<>1 OR
     (SELECT user_id FROM room_seats WHERE seat=1) IS DISTINCT FROM 'u2'
  THEN RAISE EXCEPTION 'visibility, block or seat collision'; END IF;
END $$;
INSERT INTO relationship_requests(id,sender_id,peer_id,kind,state) VALUES ('i1','u1','u2','cp','accepted'),('i2','u2','u3','cp','accepted');
INSERT INTO relationships(id,member_a,member_b,kind) VALUES ('i1','u1','u2','cp');
SELECT pg_temp.reject_sql($q$INSERT INTO relationships(id,member_a,member_b,kind) VALUES ('i2','u2','u3','cp')$q$,'23505');
UPDATE relationships SET ended_at=now() WHERE id='i1';
INSERT INTO relationships(id,member_a,member_b,kind) VALUES ('i2','u2','u3','cp');
INSERT INTO wallets(user_id) VALUES ('u1'),('u2');
INSERT INTO coin_packages VALUES ('pkg',100,100,true);
INSERT INTO recharges VALUES ('pay','u1','pkg',100,100,'sandbox','trade','paid');
INSERT INTO payment_events VALUES ('sandbox','event','pay','paid');
SELECT pg_temp.reject_sql($q$INSERT INTO payment_events VALUES ('sandbox','event2','pay','paid')$q$,'23505');
INSERT INTO wallet_entries(id,user_id,kind,recharge_id,delta,balance_after) VALUES ('credit','u1','recharge','pay',100,100);
INSERT INTO wallet_entries(id,user_id,kind,recharge_id,delta,balance_after) VALUES ('retry','u1','recharge','pay',100,200) ON CONFLICT DO NOTHING;
INSERT INTO gifts VALUES ('rose','花','https://example.invalid/rose',40,true);
INSERT INTO gift_sends(id,sender_id,gift_id,room_id,unit_coins,quantity)
VALUES ('g','u1','rose','r',40,1),('g2','u1','rose','r',40,1);
INSERT INTO gift_recipients VALUES ('g','u2'),('g','u3'),('g2','u2');
SELECT pg_temp.reject_sql($q$INSERT INTO wallet_entries(id,user_id,kind,send_id,delta,balance_after) VALUES ('fake','u1','gift','g',-1,99)$q$,'23514');
INSERT INTO wallet_entries(id,user_id,kind,send_id,delta,balance_after) VALUES ('debit','u1','gift','g',-80,20);
SELECT pg_temp.reject_sql($q$INSERT INTO wallet_entries(id,user_id,kind,send_id,delta,balance_after) VALUES ('over','u1','gift','g2',-40,0)$q$,'23514');
SELECT pg_temp.reject_sql($q$DELETE FROM wallet_entries WHERE id='credit'$q$,'23514');
INSERT INTO service_orders(id,buyer_id,seller_id,service,rate,max_minutes,status,charged)
VALUES ('order1','u1','u2','听歌',10,2,'completed',10);
INSERT INTO calls VALUES ('call1','order1','channel1','ended',now()-interval '55 seconds',now());
INSERT INTO wallet_entries(id,user_id,order_id,kind,delta,balance_after) VALUES ('charge','u1','order1','order',-10,10);
UPDATE service_orders SET status='refunded' WHERE id='order1';
INSERT INTO wallet_entries(id,user_id,order_id,kind,delta,balance_after) VALUES ('return1','u1','order1','refund',10,20);
SELECT pg_temp.reject_sql($q$INSERT INTO wallet_entries(id,user_id,order_id,kind,delta,balance_after) VALUES ('return2','u1','order1','refund',10,30)$q$,'23505');
DO $$ BEGIN
  IF (SELECT balance FROM wallets WHERE user_id='u1')<>20 OR (SELECT sum(delta) FROM wallet_entries)<>20
  THEN RAISE EXCEPTION 'wallet and journal disagree'; END IF;
END $$;
ROLLBACK;
