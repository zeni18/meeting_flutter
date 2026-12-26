import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { deflateSync } from 'node:zlib';

// Reuse the project's SVG rasterizer. Run npm ci --prefix tool/backend first.
const { Resvg } = createRequire(new URL('./backend/package.json', import.meta.url))('@resvg/resvg-js');
const out = new URL('../assets/gifts/', import.meta.url);
mkdirSync(out, { recursive: true });

// SVGA 2 MovieEntity. Only embedded PNG layers, with no audio or external URLs.
function uint(n) {
  const bytes = [];
  while (n >= 128) {
    bytes.push((n & 127) | 128);
    n >>>= 7;
  }
  return Buffer.from([...bytes, n]);
}
function field(key, value) {
  const data = typeof value === 'string' ? Buffer.from(value) : value;
  return Buffer.concat([uint(key * 8 + 2), uint(data.length), data]);
}
function floats(...values) {
  const data = Buffer.alloc(5 * values.length);
  values.forEach((n, i) => {
    data[5 * i] = (i + 1) * 8 + 5;
    data.writeFloatLE(n, 5 * i + 1);
  });
  return data;
}
const fps = 30,
  frames = 72;
const { PI, sin, cos, pow, min, max } = Math;
const tau = 2 * PI;
const shapes = {
  light: '<path d="M50 1 Q53 46 94 50 Q53 53 50 99 Q47 53 6 50 Q47 46 50 1" fill="white"/>',
  star: '<path d="M50 6 62 34 94 40 71 61 77 93 50 77 23 93 29 61 6 40 38 34Z"/>',
  heart: '<path d="M50 91C36 79 5 56 5 32C5 9 34 0 50 23C66 0 95 9 95 32C95 56 64 79 50 91Z"/>',
  petal: '<path d="M52 88Q-5 35 35 8L52 20 65 6Q96 47 52 88Z"/>',
  coin: '<circle cx="50" cy="50" r="39"/><circle cx="50" cy="50" r="30" fill="none" stroke="#ea831e" stroke-width="4"/><path d="M50 25 65 50 50 75 35 50Z" fill="#fff8bd"/>',
  snow: '<path d="M50 5V95M11 27L89 73M11 73L89 27M38 14L50 24 62 14M38 86L50 76 62 86M12 41L28 37 27 21M73 79L72 63 88 59M12 59L28 63 27 79M73 21L72 37 88 41" fill="none" stroke-width="5" stroke-linecap="round"/>',
  gem: '<path d="M4 39 24 13H76L96 39 50 92Z"/><path d="M4 39H96M24 13 50 92 76 13M32 39 50 13 68 39" fill="none" stroke="white" stroke-width="3"/>',
  bubble:
    '<circle cx="50" cy="50" r="42" fill-opacity=".28"/><path d="M23 43Q26 28 42 23" fill="none" stroke="white" stroke-width="7" stroke-linecap="round"/>',
  strip: '<rect x="31" y="6" width="38" height="88" rx="9"/>',
  paw: '<path d="M25 64Q50 18 75 64Q94 95 50 84Q6 95 25 64"/><circle cx="14" cy="46" r="10"/><circle cx="36" cy="23" r="11"/><circle cx="64" cy="23" r="11"/><circle cx="86" cy="46" r="10"/>',
};
function sprite(kind, color) {
  const svg = `<svg width="96" height="96" viewBox="0 0 100 100" xmlns="http://www.w3.org/2000/svg">
  <defs><linearGradient id="ink" x2=".4" y2="1"><stop stop-color="white"/><stop offset=".46" stop-color="#${color}"/><stop offset="1" stop-color="#${color}" stop-opacity=".65"/></linearGradient>
  <radialGradient id="halo"><stop stop-color="white"/><stop offset=".28" stop-color="#${color}" stop-opacity=".65"/><stop offset="1" stop-color="#${color}" stop-opacity="0"/></radialGradient></defs>
  <circle cx="50" cy="50" r="50" fill="url(#halo)" opacity="${kind === 'light' ? 1 : 0.32}"/>
  <g fill="url(#ink)" stroke="#${kind === 'snow' ? color : 'ffffff'}" stroke-width="1.4">${shapes[kind]}</g></svg>`;
  return new Resvg(svg).render().asPng();
}
// Each trajectory returns center-relative x, y, rotation and optional foreshortening.
// u is the particle's local lifetime; i is its index; a is its initial angle.
const scenes = [
  [
    'coin',
    'ffd033',
    (u, i, a) => [185 * sin(a) * u, 30 - 780 * u + 950 * u * u, 0.3 * sin(8 * u), cos(a + 13 * u)],
  ],
  ['snow', 'bafffb', (u, i, a) => [137 * cos(a + 2 * u), 137 * sin(a + 2 * u), a - 4 * u]],
  ['heart', 'ff649e', (u, i, a) => [132 * sin(a) + 16 * sin(10 * u), 180 - 446 * u, 0.3 * sin(a + 5 * u)]],
  ['star', 'ffdf52', (u, i, a) => [cos(a + u * 5) * 168 * (1 - u), 157 - 359 * u, a + 3 * u]],
  [
    'strip',
    '49efeb',
    (u, i, a) => [
      (i % 2 ? 1 : -1) * (180 - 300 * u),
      140 - 920 * u + 1050 * u * u + 52 * cos(a),
      a + 11 * u,
      sin(17 * u),
    ],
  ],
  [
    'paw',
    'ffbd84',
    (u, i, a) => [(i % 2 ? 1 : -1) * (98 + 34 * sin(a + 3 * u)), 225 - 445 * u + 26 * cos(a), 0.35 * sin(a)],
  ],
  ['petal', 'ff679c', (u, i, a) => [165 * cos(a + u * 5), 212 - 423 * u, a + 4 * u, cos(a + 8 * u)]],
  ['snow', 'ffeb9c', (u, i, a) => [290 - 580 * u, 130 * cos(4 * u) + sin(a) * 62, a + 5 * u]],
  [
    'petal',
    'ff254f',
    (u, i, a) => [154 * cos(a) + 30 * sin(8 * u + a), -321 + 600 * u, a + 5 * u, cos(a + 7 * u)],
  ],
  [
    'heart',
    'fa66ee',
    (u, i, a) => {
      const r = 1.7 - 0.7 * min(1, u * 2);
      return [
        r * 147 * sin(a) ** 3,
        -r * 9 * (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) - 25,
        0,
      ];
    },
  ],
  ['light', 'ffcb46', (u, i, a) => [167 * cos(a) * u, 234 * sin(a) * u, a]],
  [
    'petal',
    'bc7aff',
    (u, i, a) => [sin(a + u * 4) * (90 + 95 * u), cos(a + u * 4) * (90 + 95 * u), a + 6 * u],
  ],
  ['bubble', '83e9ff', (u, i, a) => [162 * cos(a) + 19 * sin(9 * u + a), 308 - 609 * u, 0]],
  [
    'gem',
    '58daff',
    (u, i, a) => [
      151 * cos(a + 3 * u),
      89 * sin(a + 3 * u) + 57 * cos(a + 3 * u),
      0.2 * sin(7 * u),
      cos(a + 6 * u),
    ],
  ],
  [
    'strip',
    'ff7dce',
    (u, i, a) => [174 * cos(a) + 16 * sin(9 * u + a), -300 + 588 * u, a + 7 * u, cos(a + 8 * u)],
  ],
  ['star', 'f7aaff', (u, i, a) => [260 - 520 * u, -360 + 400 * u + 218 * sin(a), a + 5 * u]],
];
for (const [id, [kind, color, path]] of scenes.entries()) {
  const movie = [
    field(1, '2.0.0'),
    field(2, Buffer.concat([floats(375, 720), uint(24), uint(fps), uint(32), uint(frames)])),
  ];
  const images = [
    [kind, color],
    ['light', color],
    [kind, kind === 'strip' ? 'ffcd48' : 'fff2b2'],
  ];
  images.forEach(([shape, tint], i) =>
    movie.push(field(3, Buffer.concat([field(1, 'p' + i), field(2, sprite(shape, tint))]))),
  );
  const count = id === 9 ? 40 : 32;
  for (let i = 0; i < count; i++) {
    const image = i % 2 ? 1 : i % 6 === 2 ? 2 : 0;
    const layer = [field(1, 'p' + image)];
    const angle = (tau * i) / count;
    const seed = ((i * 17) % 31) / 31;
    const size = image === 1 ? 9 + 14 * seed : 15 + 18 * seed;
    const layout = field(2, floats(0, 0, size, size));
    for (let f = 0; f < frames; f++) {
      const u = (f / (frames - 1) - seed * 0.23) / 0.76;
      if (u <= 0 || u >= 1) {
        layer.push(field(2, floats(0)));
        continue;
      }
      const [x, y, r, sx = 1] = path(u, i, angle);
      const scale = pow(sin(PI * u), 0.42);
      const c = cos(r) * scale,
        s = sin(r) * scale;
      const w = max(0.09, Math.abs(sx));
      const tx = 187.5 + x - ((c * w - s) * size) / 2,
        ty = 360 + y - ((s * w + c) * size) / 2;
      const opacity = min(1, u * 7, (1 - u) * 5) * (image === 1 ? 0.73 + 0.27 * cos(24 * u) : 1);
      layer.push(
        field(2, Buffer.concat([floats(opacity), layout, field(3, floats(c * w, s * w, -s, c, tx, ty))])),
      );
    }
    movie.push(field(4, Buffer.concat(layer)));
  }
  writeFileSync(new URL(id + '.svga', out), deflateSync(Buffer.concat(movie), { level: 9 }));
}
