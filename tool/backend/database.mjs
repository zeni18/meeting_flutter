import { PGlite } from '@electric-sql/pglite';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';

export const dir = new URL('../../docs/backend/', import.meta.url);
mkdirSync(new URL('../../build/', dir), { recursive: true });
export const read = (name) => readFileSync(new URL(name, dir), 'utf8').replaceAll('\r', '');
export const write = (name, content) => writeFileSync(new URL(name, dir), content);
const core = read('core_02.sql');
const upgrade = read('upgrade_03.sql');
const schema =
  '-- 花选 0.3 · PostgreSQL 16+ · 空库安装。由 core_02.sql 与 upgrade_03.sql 生成。\n' +
  core.slice(core.indexOf('BEGIN;'), core.lastIndexOf('COMMIT;')) +
  upgrade.slice(upgrade.indexOf('SET LOCAL'));
write('schema.sql', schema);

const db = new PGlite();
const rows = async (sql) => (await db.query(sql)).rows;
try {
  console.log((await rows('select version() as version'))[0].version);
  // Verify an upgrade with historical rows inserted in reverse chronological order.
  await db.exec(core);
  await db.exec(`SET search_path=huaxuan,pg_catalog;
    INSERT INTO accounts(id,phone_key) VALUES('a',decode(repeat('01',32),'hex')),('b',decode(repeat('02',32),'hex'));
    INSERT INTO profiles(user_id,display_name,avatar,gender,role,age) VALUES
      ('a','A',1,'女生','消费用户',25),('b','B',2,'男生','陪伴师',25);
    INSERT INTO conversations(member_a,member_b) VALUES('a','b');
    INSERT INTO messages(id,sender_id,recipient_id,body,sent_at) VALUES
      ('later','a','b','second',now()),('first','b','a','first',now()-interval '1 day');`);
  await db.exec(upgrade);
  assert.deepEqual(
    (await rows('select id from messages order by seq')).map((r) => r.id),
    ['first', 'later'],
  );
  assert.equal((await rows('select count(*)::int n from wallets where balance=0'))[0].n, 2);
  // This database is ephemeral and created by this process.
  await db.exec('DROP SCHEMA huaxuan CASCADE');
  for (const file of ['schema.sql', 'queries.sql', 'smoke.sql', 'extensions_smoke.sql']) {
    const result = await db.exec(read(file));
    if (file.endsWith('smoke.sql'))
      assert.equal((await rows('select count(*)::int n from accounts'))[0].n, 0);
    console.log(file, result.length, 'statements OK');
  }
  const tables = await rows(`select c.relname as name,obj_description(c.oid) as title
    from pg_class c where c.relnamespace='huaxuan'::regnamespace and c.relkind='r' order by c.oid`);
  const columns =
    await rows(`select c.relname as tbl,a.attname as name,format_type(a.atttypid,a.atttypmod) as type,
    a.attnotnull as required, pg_get_expr(d.adbin,d.adrelid) as expr,a.attidentity as identity
    from pg_class c join pg_attribute a on c.oid=a.attrelid
    left join pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum
    where c.relnamespace='huaxuan'::regnamespace and c.relkind='r' and a.attnum>0 and not a.attisdropped
    order by c.oid,a.attnum`);
  const keys = await rows(`select c.relname as tbl,k.contype as kind, p.relname as parent,
      array(select a.attname::text from unnest(k.conkey) with ordinality as x(num,pos)
        join pg_attribute a on a.attrelid=c.oid and a.attnum=x.num order by x.pos) as cols,
      array(select a.attname::text from unnest(k.confkey) with ordinality as x(num,pos)
        join pg_attribute a on a.attrelid=p.oid and a.attnum=x.num order by x.pos) as refs,
      pg_get_constraintdef(k.oid) as rule
    from pg_constraint k join pg_class c on c.oid=k.conrelid left join pg_class p on p.oid=k.confrelid
    where k.connamespace='huaxuan'::regnamespace order by c.oid,k.oid`);
  const indexes = await rows(
    `select tablename as tbl,indexdef from pg_indexes where schemaname='huaxuan' order by indexname`,
  );
  console.log(tables.length, columns.length, keys.filter((k) => k.kind === 'f').length);
  write('../../build/catalog.json', JSON.stringify({ tables, columns, keys, indexes }, null, 2));
} catch (e) {
  console.error(
    e.message,
    e.detail,
    e.where,
    e.query?.slice(Math.max(0, e.position - 100), Number(e.position) + 100),
  );
  process.exitCode = 1;
} finally {
  await db.close();
}
