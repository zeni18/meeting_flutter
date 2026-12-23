import './database.mjs';
import '../export_er.mjs';
import { read, write } from './database.mjs';
import { instance } from '@viz-js/viz';
import { Resvg } from '@resvg/resvg-js';
import SwaggerParser from '@apidevtools/swagger-parser';
import Ajv from 'ajv-draft-04';
import assert from 'node:assert/strict';

if (process.exitCode) process.exit(process.exitCode);
const { tables, columns, keys, indexes } = JSON.parse(read('../../build/catalog.json'));
const api = JSON.parse(read('../openapi.json'));
const resolved = await SwaggerParser.validate(structuredClone(api));
const ajv = new Ajv({ strict: false, validateFormats: false });
for (const methods of Object.values(resolved.paths)) {
  for (const op of Object.values(methods)) {
    for (const part of [op.requestBody, ...Object.values(op.responses)]) {
      if (!part) continue;
      const { schema, example } = part.content['application/json'];
      const validate = ajv.compile(schema);
      if (example !== undefined)
        assert(validate(example), op.operationId + ' ' + ajv.errorsText(validate.errors));
      if (part === op.requestBody && op['x-media-example']) {
        assert(validate(op['x-media-example']));
        assert(!validate({ type: 'voice', mediaUrl: 'file:///local.m4a' }));
        assert(!validate({ ...op['x-media-example'], text: 'ambiguous' }));
      }
    }
  }
}
const groups = [
  [
    '账户、认证与匹配',
    'accounts sms_challenges auth_sessions password_credentials request_keys profiles match_requests match_candidates',
  ],
  [
    '用户展示与通讯录',
    'profile_labels follows profile_badges media_assets profile_media contact_settings quick_replies reports',
  ],
  [
    '私聊与通知',
    'conversations messages conversation_state hidden_messages notifications notification_preferences',
  ],
  ['亲密关系与通话', 'relationship_requests relationships cp_members intimacy_events service_orders calls'],
  [
    '广场与运营',
    'moments moment_media topics moment_topics moment_likes featured_moments web_pages placements',
  ],
  ['语音房与麦位', 'rooms room_favorites room_presence room_seats seat_requests room_events'],
  ['充值与金币流水', 'wallets coin_packages recharges payment_events wallet_entries'],
  ['礼物与收礼人', 'gifts gift_sends gift_recipients'],
].map(([title, tbls], i) => ({ title, n: '0' + (i + 1), names: tbls.split(' ') }));
const names = new Map(tables.map((t) => [t.name, t.title]));
assert.deepEqual(groups.flatMap((g) => g.names).sort(), [...names.keys()].sort());
const foreign = keys.filter((k) => k.kind === 'f');
const constraints = (t) => keys.filter((k) => k.tbl === t);
const fields = (t) => columns.filter((c) => c.tbl === t);
const unique = (k) =>
  constraints(k.tbl).some((p) => ['p', 'u'].includes(p.kind) && p.cols.every((c) => k.cols.includes(c)));
const nullable = (k) => fields(k.tbl).some((c) => k.cols.includes(c.name) && !c.required);
const flags = (c) =>
  [
    ...new Set(
      constraints(c.tbl)
        .filter((k) => k.cols.includes(c.name) && (k.kind !== 'u' || k.cols.length === 1))
        .map((k) => ({ p: 'PK', u: 'UK', f: 'FK' })[k.kind])
        .filter(Boolean),
    ),
  ]
    .sort()
    .reverse()
    .join(', ');
const short = (t) =>
  t.replace('timestamp with time zone', 'timestamptz').replace('character varying', 'varchar');
const inline = (s) => '\x60' + s + '\x60';
const code = (s) => inline(s.replaceAll('|', '&#124;').replaceAll('\n', ' '));
const links = groups.map((g) => '[' + g.n + ' ' + g.title + '](#d' + g.n + ')').join(' · ');
const ops = Object.entries(api.paths).flatMap(([path, methods]) =>
  Object.entries(methods).map(([method, op]) => ({ ...op, path, method: method.toUpperCase() })),
);
assert.equal(new Set(ops.map((o) => o.operationId)).size, ops.length);
const count = (t) => ops.filter((o) => o['x-stage'] === t).length;
const summary = tables.length + ' 张表 · ' + columns.length + ' 个字段 · ' + foreign.length + ' 个外键';
const index = [
  '# 接口与数据表对照 · ' + api.info.version,
  '',
  '共 ' +
    ops.length +
    ' 个 HTTP 操作。Flutter 基础调用 ' +
    count('flutter') +
    ' 个，本地 Mock 删除 ' +
    count('mock') +
    ' 个，待实现设计 ' +
    count('proposed') +
    ' 个。状态针对调用来源，均未连接真实服务端。',
  '',
  '[导入 OpenAPI](../openapi.json) · [业务规则](extensions.md) · [字段与 ER 图](dictionary.md)',
  '',
  '路径中的 id 在 conversations 下表示对方用户 ID。参数后的星号表示必填。列表字段按数组描述，字段类型、枚举、校验和响应结构详见 OpenAPI。',
  '',
];
function shape(s) {
  if (!s) return '—';
  if (s.$ref) return s.$ref.split('/').at(-1);
  if (s.oneOf) return s.oneOf.map(shape).join(' 或 ');
  return Object.keys(s.properties ?? {})
    .map((k) => k + (s.required?.includes(k) ? '*' : ''))
    .join('、');
}
for (const tag of new Set(ops.map((op) => op.tags[0]))) {
  index.push(
    '## ' + tag,
    '',
    '| 操作与来源 | 路由 | 请求参数 | 成功响应 | 关联表 |',
    '|---|---|---|---|---|',
  );
  for (const op of ops.filter((o) => o.tags[0] === tag)) {
    const phase = { flutter: '基础', mock: 'Mock', proposed: '设计' }[op['x-stage']];
    const params = (op.parameters ?? [])
      .filter((p) => p.in !== 'path')
      .map((p) => p.name + (p.required ? '*' : ''));
    if (op.requestBody) params.push(shape(op.requestBody.content['application/json'].schema));
    const refs = op['x-tables'].map((t) => {
      assert(names.has(t), t);
      return '[' + t + '](dictionary.md#db-' + t + ')';
    });
    index.push(
      '| ' +
        op.summary +
        ' · ' +
        phase +
        '<br>' +
        inline(op.operationId) +
        ' | ' +
        inline(op.method + ' ' + op.path) +
        ' | ' +
        (params.join('、') || '—') +
        ' | ' +
        shape(op.responses['200'].content['application/json'].schema) +
        ' | ' +
        refs.join('、') +
        ' |',
    );
  }
  index.push('');
}
write('operations.md', index.join('\n'));
const dictionary = [
  '# PostgreSQL 数据字典与分区 ER 图',
  '',
  summary,
  '',
  links,
  '',
  '[高清 PNG](er.png) · [矢量 SVG](er.svg) · [完整 Mermaid](er.mmd) · [接口反查](operations.md) · [建表 SQL](schema.sql)',
  '',
  '每张图按外键所在表分组，跨组引用的父表只显示表名。PK 为主键，FK 为外键，UK 为单列唯一键。复合唯一、条件索引和检查约束见各表明细。public_id 为 1 到 64 位字母、数字、下划线或连字符。',
  '',
];
function mermaid(list) {
  const lines = ['erDiagram', '    direction TB'];
  for (const t of list) {
    lines.push('    ' + t + '["' + names.get(t) + ' · ' + t + '"] {');
    for (const c of fields(t))
      lines.push('        ' + [short(c.type).split('(')[0], c.name, flags(c)].filter(Boolean).join(' '));
    lines.push('    }');
  }
  for (const k of foreign.filter((f) => list.includes(f.tbl))) {
    lines.push(
      '    ' +
        k.parent +
        ' ' +
        (nullable(k) ? '|o' : '||') +
        '--' +
        (unique(k) ? 'o|' : 'o{') +
        ' ' +
        k.tbl +
        ' : "' +
        k.cols.join(', ') +
        '"',
    );
  }
  return lines.join('\n') + '\n';
}
write('er.mmd', mermaid([...names.keys()]));
const viz = await instance();
const W = 2680,
  H = 3650;
const svg = [
  '<svg xmlns="http://www.w3.org/2000/svg" width="' +
    W +
    '" height="' +
    H +
    '" viewBox="0 0 ' +
    W +
    ' ' +
    H +
    '">',
  '<rect width="100%" height="100%" fill="#0d172a"/>',
];
function text(x, y, size, s, color = '#f1f5ff', weight = 400) {
  svg.push(
    '<text x="' +
      x +
      '" y="' +
      y +
      '" font-family="Microsoft YaHei" font-size="' +
      size +
      '" fill="' +
      color +
      '" font-weight="' +
      weight +
      '">' +
      s +
      '</text>',
  );
}
text(66, 95, 52, '花选   /   数据库实体关系图', undefined, 700);
text(68, 158, 28, 'PostgreSQL    ·    v0.3     /     ' + summary, '#a9c1dd');
text(1490, 90, 26, '箭头由父表指向子表，虚线表示外键可空。', '#cedbec');
text(1490, 148, 26, '浅灰节点为跨区引用，连线上标注外键列名。', '#cedbec');
for (const [i, g] of groups.entries()) {
  const local = g.names;
  const fks = foreign.filter((k) => local.includes(k.tbl));
  dictionary.push(
    '<a id="d' + g.n + '"></a>',
    '',
    '## ' + g.n + ' ' + g.title,
    '',
    '```mermaid',
    mermaid(local).trimEnd(),
    '```',
    '',
  );
  for (const t of local) {
    const opsFor = ops.filter((o) => o['x-tables'].includes(t)).map((o) => inline(o.operationId));
    assert(opsFor.length, t);
    dictionary.push(
      '<a id="db-' + t + '"></a>',
      '',
      '### ' + names.get(t) + ' · ' + inline(t),
      '',
      opsFor.join('、'),
      '',
      '| 字段 | 类型 | 非空 | 键 | 默认值或计算式 |',
      '|---|---|---|---|---|',
    );
    for (const c of fields(t)) {
      dictionary.push(
        '| ' +
          inline(c.name) +
          ' | ' +
          short(c.type) +
          ' | ' +
          (c.required ? '是' : '否') +
          ' | ' +
          flags(c) +
          ' | ' +
          (c.identity ? 'IDENTITY' : c.expr ? code(c.expr) : '—') +
          ' |',
      );
    }
    dictionary.push('');
    for (const k of constraints(t)) dictionary.push('- ' + code(k.rule));
    for (const k of indexes.filter(
      (k) => k.tbl === t && (!k.indexdef.includes('CREATE UNIQUE INDEX') || k.indexdef.includes(' WHERE ')),
    ))
      dictionary.push('- ' + code(k.indexdef));
    dictionary.push('');
  }
  const accent = ['#135f93', '#087565', '#5a49ad', '#a53c64', '#755516', '#176884', '#4853a0', '#a24239'][i];
  const x = 50 + (i % 2) * 1305,
    y = 207 + Math.floor(i / 2) * 855;
  svg.push('<rect x="' + x + '" y="' + y + '" width="1275" height="823" rx="28" fill="#f5f8fd"/>');
  text(x + 35, y + 60, 33, g.n + '     ' + g.title, accent, 700);
  text(x + 1000, y + 56, 22, local.length + ' 张表   /   ' + fks.length + ' 个外键', '#526580');
  const dot = [
    'digraph ER {',
    'graph [rankdir=LR, bgcolor=transparent, nodesep=.32, ranksep=.48, pad=.1];',
    'node [shape=box, style="rounded,filled",fontname="Arial", fontsize=16, height=.76,margin=".24,.10", penwidth=1.3];',
    'edge [fontname="Arial",fontsize=11.5, color="#67819f",fontcolor="#30435e",arrowsize=.75,penwidth=1.4];',
  ];
  const nodes = new Set([...local, ...fks.map((k) => k.parent)]);
  for (const t of nodes) {
    const own = local.includes(t);
    dot.push(
      '"' +
        t +
        '" [label="' +
        names.get(t) +
        '\\n' +
        t +
        '",fillcolor="' +
        (own ? '#ffffff' : '#e6edf6') +
        '",color="' +
        (own ? accent : '#adbed2') +
        '",fontcolor="' +
        (own ? accent : '#51637c') +
        '"];',
    );
  }
  for (const k of fks)
    dot.push(
      '"' +
        k.parent +
        '" -> "' +
        k.tbl +
        '" [label="' +
        k.cols.join(',\\n') +
        '",style=' +
        (nullable(k) ? 'dashed' : 'solid') +
        ',arrowhead=' +
        (unique(k) ? 'normal' : 'crow') +
        '];',
    );
  const xml = viz.renderString(dot.join('\n') + '\n}', { format: 'svg' });
  const [, vw, vh] = xml.match(/viewBox="0\.00 0\.00 ([\d.]+) ([\d.]+)"/);
  const scale = Math.min(1190 / vw, 690 / vh, 2.35);
  const dx = x + (1275 - vw * scale) / 2,
    dy = y + 87 + (700 - vh * scale) / 2;
  const graph = xml
    .slice(xml.indexOf('<g id="graph'), xml.lastIndexOf('</svg>'))
    .replaceAll('font-family="Arial"', 'font-family="Microsoft YaHei"')
    .replaceAll('id="', 'id="d' + i + '-');
  svg.push('<g transform="translate(' + dx + ' ' + dy + ') scale(' + scale + ')">' + graph + '</g>');
}
svg.push('</svg>');
write('dictionary.md', dictionary.join('\n'));
const artwork = svg.join('\n');
write('er.svg', artwork + '\n');
const fontFiles = process.env.ER_FONT ? [process.env.ER_FONT] : [];
const image = new Resvg(artwork, { font: { fontFiles, defaultFontFamily: 'Microsoft YaHei' } }).render();
write('er.png', image.asPng());
write(
  '../../build/er-preview.png',
  new Resvg(artwork, { fitTo: { mode: 'width', value: 1180 }, font: { fontFiles } }).render().asPng(),
);
console.log(summary, ops.length, 'operations, OpenAPI OK');
