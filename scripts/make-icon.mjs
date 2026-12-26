// Draws the 1024px app icon (a white Z on black) with no dependencies: node scripts/make-icon.mjs
import { deflateSync, crc32 } from 'node:zlib';
import { writeFileSync } from 'node:fs';
const N = 1024, S = 3, L = 282, R = 742, T = 272, B = 752, W = 112;
const inside = (x, y) => {
  if (x < L || x > R || y < T || y > B) return false;
  if (y < T + W || y > B - W) return true;
  const mid = R - 78 - (y - T - W) / (B - T - 2 * W) * (R - L - 156);
  return Math.abs(x - mid) < 78;
};
const raw = Buffer.alloc(N * (N * 3 + 1));
for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
  let hit = 0;
  for (let i = 0; i < S; i++) for (let j = 0; j < S; j++) hit += inside(x + (i + .5) / S, y + (j + .5) / S);
  raw.fill(Math.round(hit / (S * S) * 245), y * (N * 3 + 1) + 1 + x * 3, y * (N * 3 + 1) + 4 + x * 3);
}
const chunk = (type, data) => { const b = Buffer.concat([Buffer.from(type), data]); const o = Buffer.alloc(b.length + 8); o.writeUInt32BE(data.length, 0); b.copy(o, 4); o.writeUInt32BE(crc32(b) >>> 0, b.length + 4); return o; };
const head = Buffer.alloc(13); head.writeUInt32BE(N, 0); head.writeUInt32BE(N, 4); head[8] = 8; head[9] = 2;
writeFileSync(new URL('../Zorem/Assets.xcassets/AppIcon.appiconset/icon.png', import.meta.url), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
