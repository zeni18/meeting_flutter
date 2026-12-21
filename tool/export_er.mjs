// node tool/export_er.mjs
// The schema uses one column per line and both inline and composite foreign keys.
import { readFileSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const dir = new URL('../docs/backend/', import.meta.url);
// Center x, center y, width. Each entity is 108 units tall.
const layout = {
  auth_sessions: [278, 224, 300],
  accounts: [900, 224, 280],
  sms_challenges: [1522, 224, 308],
  profile_labels: [220, 397, 314],
  moments: [220, 554, 314],
  profiles: [900, 474, 364],
  follows: [1580, 474, 314],
  rooms: [447, 828, 284],
  conversations: [1050, 828, 292],
  match_requests: [1410, 828, 292],
  room_favorites: [212, 1112, 306],
  room_presence: [686, 1112, 306],
  messages: [1050, 1112, 292],
  match_candidates: [1550, 1112, 346],
};

// Foreign key → label, center x/y, waypoints from parent to child.
const routes = {
  'auth_sessions.user_id': [
    '建立会话',
    595,
    224,
    [
      [760, 224],
      [428, 224],
    ],
  ],
  'profiles.user_id': [
    '建立资料',
    900,
    346,
    [
      [900, 278],
      [900, 420],
    ],
  ],
  'profile_labels.user_id': [
    '添加标签或技能',
    515,
    397,
    [
      [718, 445],
      [642, 445],
      [642, 397],
      [377, 397],
    ],
  ],
  'moments.author_id': [
    '发布动态',
    519,
    554,
    [
      [718, 504],
      [642, 504],
      [642, 554],
      [377, 554],
    ],
  ],
  'follows.follower_id': [
    '发起关注',
    1253,
    448,
    [
      [1082, 448],
      [1423, 448],
    ],
  ],
  'follows.target_id': [
    '被关注',
    1253,
    500,
    [
      [1082, 500],
      [1423, 500],
    ],
  ],
  'room_favorites.user_id': [
    '收藏房间',
    153,
    984,
    [
      [756, 528],
      [756, 636],
      [153, 636],
      [153, 1058],
    ],
  ],
  'rooms.owner_id': [
    '创建房间',
    447,
    711,
    [
      [804, 528],
      [804, 665],
      [447, 665],
      [447, 774],
    ],
  ],
  'room_presence.user_id': [
    '进入房间',
    749,
    984,
    [
      [852, 528],
      [852, 706],
      [749, 706],
      [749, 1058],
    ],
  ],
  'conversations.member_a': [
    '成员 A',
    983,
    710,
    [
      [900, 528],
      [900, 673],
      [983, 673],
      [983, 774],
    ],
  ],
  'conversations.member_b': [
    '成员 B',
    1117,
    710,
    [
      [948, 528],
      [948, 642],
      [1117, 642],
      [1117, 774],
    ],
  ],
  'match_requests.requester_id': [
    '发起匹配',
    1410,
    710,
    [
      [996, 528],
      [996, 611],
      [1410, 611],
      [1410, 774],
    ],
  ],
  'match_candidates.candidate_id': [
    '作为候选人',
    1650,
    984,
    [
      [1044, 528],
      [1044, 580],
      [1650, 580],
      [1650, 1058],
    ],
  ],
  'room_favorites.room_id': [
    '被收藏',
    272,
    984,
    [
      [391, 882],
      [391, 930],
      [272, 930],
      [272, 1058],
    ],
  ],
  'room_presence.room_id': [
    '容纳成员',
    622,
    984,
    [
      [503, 882],
      [503, 930],
      [622, 930],
      [622, 1058],
    ],
  ],
  'messages.member_a,member_b': [
    '包含消息',
    1050,
    974,
    [
      [1050, 882],
      [1050, 1058],
    ],
  ],
  'match_candidates.request_id,requester_id': [
    '列出候选',
    1450,
    984,
    [
      [1410, 882],
      [1410, 927],
      [1450, 927],
      [1450, 1058],
    ],
  ],
};

// Keep the diagrams in Markdown so that each document renders independently.
function embed(file, section, lines) {
  const url = new URL(file, dir);
  const md = readFileSync(url, 'utf8');
  const start = '<!-- er:' + section + ' -->';
  const end = '<!-- /er:' + section + ' -->';
  const i = md.indexOf(start),
    j = md.indexOf(end);
  assert(i >= 0 && j > i, 'Missing diagram markers in ' + file);
  const block = [start, '', '```mermaid', ...lines, '```', '', ''].join('\n');
  writeFileSync(url, md.slice(0, i) + block + md.slice(j));
}

function exportDiagram() {
  const sql = readFileSync(new URL('schema.sql', dir), 'utf8').replaceAll('\r', '');
  const names = new Map([...sql.matchAll(/COMMENT ON TABLE (\w+) IS '([^']+)';/g)].map((m) => [m[1], m[2]]));
  const tables = [...sql.matchAll(/CREATE TABLE (\w+) \(\n([\s\S]*?)\n\);/g)];
  const edges = [];
  const mermaid = ['erDiagram', '    direction TB'];
  const overview = [
    'erDiagram',
    ...Array.from(names, ([id, title]) => `    ${id}["${id}<br/>${title}"]`),
    '',
  ];
  const split = (s) => s.split(',').map((v) => v.trim());
  for (const [, child, body] of tables) {
    const fields = body
      .split('\n')
      .map((s) => s.trim())
      .filter((s) => /^[a-z]/.test(s));
    const pk =
      body.match(/PRIMARY KEY \((.+?)\)/)?.[1] ?? fields.find((s) => s.includes('PRIMARY KEY')).split(' ')[0];
    const fkColumns = new Set();
    for (const line of body.split('\n').filter((s) => s.includes('REFERENCES'))) {
      const [, parent, ref] = line.match(/REFERENCES (\w+)\((.+?)\)/);
      const keys = split(line.match(/FOREIGN KEY \((.+?)\)/)?.[1] ?? line.trim().split(' ')[0]);
      keys.forEach((k) => fkColumns.add(k));
      const key = child + '.' + keys.join(',');
      const [label, x, y, points] = routes[key] ?? [];
      assert(points, 'Missing route for ' + key);
      const unique = split(pk).join() === keys.join();
      edges.push({ parent, child, key, ref, label, x, y, points, unique });
    }
    mermaid.push(`    ${child}["${child} · ${names.get(child)}"] {`);
    for (const field of fields) {
      const [col, type] = field.split(' ');
      const flags = [
        split(pk).includes(col) && 'PK',
        fkColumns.has(col) && 'FK',
        field.includes(' UNIQUE') && 'UK',
      ].filter(Boolean);
      mermaid.push('        ' + [type.split(/[,(]/)[0], col, flags.join(', ')].filter(Boolean).join(' '));
    }
    mermaid.push('    }');
  }
  assert.deepEqual(new Set(tables.map((m) => m[1])), new Set(names.keys()));
  assert.deepEqual(new Set(names.keys()), new Set(Object.keys(layout)));
  assert.deepEqual(new Set(edges.map((e) => e.key)), new Set(Object.keys(routes)));
  for (const e of edges) {
    const relationship = `    ${e.parent} ${e.unique ? '||--o|' : '||--o{'} ${e.child} : "${e.label}"`;
    mermaid.push(relationship);
    overview.push(relationship);
  }
  for (const file of ['README.md', '../server-api.md', '../../README.md']) {
    embed(file, 'overview', overview);
  }
  embed('README.md', 'fields', mermaid);
  writeFileSync(new URL('er.mmd', dir), mermaid.join('\n') + '\n');
  writeFileSync(new URL('er.svg', dir), drawDiagram(names, edges));
}

function drawDiagram(names, edges) {
  const bg = '#292929',
    ink = '#f5f3ef',
    line = '#babbbd';
  const svg = [
    '<svg xmlns="http://www.w3.org/2000/svg" width="1800" height="1250" viewBox="0 0 1800 1250" role="img" aria-labelledby="title desc">',
    '<title id="title">花选 · 核心关系</title>',
    '<desc id="desc">用户资料连接关注、动态、房间、私聊和匹配。双短线表示恰好一条，圆圈与短线表示零或一条，圆圈与三叉表示零到多条。</desc>',
    '<style>text{font-family:"Microsoft YaHei","Noto Sans CJK SC",sans-serif} .link:hover path,.link:hover circle{stroke:#97caff;stroke-width:3}.link:hover text{fill:#97caff}</style>',
    `<rect width="1800" height="1250" fill="${bg}"/>`,
  ];
  // In a standalone SVG, hovering a table or navigating to it by keyboard isolates its links.
  const rules = [...names.keys()]
    .map((id) => {
      const active = 'svg:has(#' + id + ':is(:hover,:focus)) ';
      return (
        active +
        '.link:not(.rel-' +
        id +
        '){opacity:.18}' +
        active +
        '.rel-' +
        id +
        ' path{stroke:#92c2ff;stroke-width:2.6}' +
        active +
        '.rel-' +
        id +
        ' text{fill:#badaff}'
      );
    })
    .join('\n');
  svg.push('<style>.entity:is(:hover,:focus) rect{stroke:#badaff;stroke-width:4}' + rules + '</style>');
  function text(x, y, value, size, anchor = 'middle', color = ink, weight = 400) {
    svg.push(
      `<text x="${x}" y="${y}" font-size="${size}" font-weight="${weight}" text-anchor="${anchor}" fill="${color}">${value}</text>`,
    );
  }
  function path(d, stroke = line, width = 1.8) {
    svg.push(
      `<path d="${d}" stroke="${stroke}" stroke-width="${width}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`,
    );
  }
  // Maximum cardinality touches the entity. Minimum cardinality sits farther out.
  function end([x, y], [x2, y2], kind) {
    const a = Math.round((Math.atan2(y2 - y, x2 - x) * 180) / Math.PI);
    svg.push(`<g transform="translate(${x} ${y}) rotate(${a})">`);
    if (kind.endsWith('many')) path('M0 -12 L20 0 L0 12');
    else path('M12 -12 V12');
    if (kind.startsWith('zero'))
      svg.push(`<circle cx="31" cy="0" r="7.6" fill="${bg}" stroke="${ink}" stroke-width="2"/>`);
    else path('M24 -12 V12');
    svg.push('</g>');
  }
  function rounded(points) {
    let d = 'M' + points[0].join(' ');
    for (let i = 1; i < points.length - 1; i++) {
      const [x, y] = points[i];
      const toward = ([a, b]) => [x + Math.sign(a - x) * 10, y + Math.sign(b - y) * 10].join(' ');
      d += ' L' + toward(points[i - 1]) + ' Q' + x + ' ' + y + ' ' + toward(points[i + 1]);
    }
    return d + ' L' + points.at(-1).join(' ');
  }
  function onBoundary([x, y], table) {
    const [cx, cy, width] = layout[table];
    assert.equal(Math.max(Math.abs(x - cx) / (width / 2), Math.abs(y - cy) / 54), 1, table);
  }
  text(58, 68, '花选 · 核心关系', 36, 'start', ink, 700);
  text(59, 106, names.size + ' 张表    /    ' + edges.length + ' 条外键关系', 19, 'start', '#c4c6ca');
  for (const [i, [kind, caption]] of [
    ['one-one', '恰好一条'],
    ['zero-one', '零或一条'],
    ['zero-many', '零到多条'],
    ['one-many', '一到多条'],
  ].entries()) {
    const x = 760 + i * 251;
    path(`M${x} 75 h72`);
    end([x, 75], [x + 72, 75], kind);
    text(x + 84, 82, caption, 20, 'start');
  }
  path('M59 132 H1741', '#4c4c4e', 1.5);
  for (const { parent, child, key, ref, label, x, y, points, unique } of edges) {
    onBoundary(points[0], parent);
    onBoundary(points.at(-1), child);
    svg.push(`<g class="link rel-${parent} rel-${child}"><title>${key} → ${parent}.${ref}</title>`);
    path(rounded(points));
    end(points[0], points[1], 'one-one');
    end(points.at(-1), points.at(-2), unique ? 'zero-one' : 'zero-many');
    const width = [...label].reduce((w, k) => w + (k.charCodeAt(0) > 127 ? 22 : 12), 18);
    svg.push(`<rect x="${x - width / 2}" y="${y - 17}" width="${width}" height="34" fill="${bg}"/>`);
    text(x, y + 8, label, 21, 'middle', ink, 700);
    svg.push('</g>');
  }
  for (const [table, [x, y, w]] of Object.entries(layout)) {
    const left = x - w / 2;
    svg.push(
      `<g id="${table}" class="entity" tabindex="0" aria-label="${table} ${names.get(table)}"><rect x="${left}" y="${y - 54}" width="${w}" height="108" fill="#321f18" stroke="#83afe7" stroke-width="1.8"/>`,
    );
    text(left + 24, y - 5, table, 23, 'start');
    text(left + 24, y + 28, names.get(table), 22, 'start', ink, 700);
    svg.push('</g>');
  }
  text(1522, 311, '注册前即可验证，无账号外键', 18, 'middle', '#c4c6ca');
  text(
    900,
    1223,
    '从一张表沿连线看向另一张表。靠近目标表的符号表示一条来源记录能关联多少条目标记录。',
    19,
    'middle',
    '#c4c6ca',
  );
  svg.push('</svg>');
  return svg.join('\n') + '\n';
}

exportDiagram();
