// Tekent het app-icoon (groen vlak, opkomende zon boven een dagboog) als PNG, zonder externe pakketten.
// Gebruik: node web/tools/make-icons.mjs
import { writeFileSync, mkdirSync } from 'node:fs';
import { deflateSync } from 'node:zlib';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const out = join(dirname(fileURLToPath(import.meta.url)), '..', 'icons');
mkdirSync(out, { recursive: true });

const crcTable = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = (buf) => { let c = 0xffffffff; for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
  return Buffer.concat([len, td, c]);
}
function png(size, pixel) {
  const raw = Buffer.alloc((size * 4 + 1) * size);
  for (let y = 0; y < size; y++) {
    raw[y * (size * 4 + 1)] = 0;
    for (let x = 0; x < size; x++) {
      // 4× supersampling voor zachte randen
      let r = 0, g = 0, b = 0;
      for (let sy = 0; sy < 2; sy++) for (let sx = 0; sx < 2; sx++) { const p = pixel((x + (sx + 0.5) / 2) / size, (y + (sy + 0.5) / 2) / size); r += p[0]; g += p[1]; b += p[2]; }
      const o = y * (size * 4 + 1) + 1 + x * 4; raw[o] = r / 4; raw[o + 1] = g / 4; raw[o + 2] = b / 4; raw[o + 3] = 255;
    }
  }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(size, 0); ihdr.writeUInt32BE(size, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
const green = [47, 107, 79], leaf = [124, 195, 156], sun = [255, 211, 107], cream = [245, 242, 234];
function pixel(u, v) {
  const dx = u - 0.5, dy = v - 0.62;
  const d = Math.hypot(dx, dy);
  if (d < 0.17) return sun;                                    // zon
  if (d < 0.23 && dy < 0) return [ (sun[0] + green[0]) / 2, (sun[1] + green[1]) / 2, (sun[2] + green[2]) / 2 ]; // gloed
  if (v > 0.62 && v < 0.67 && u > 0.18 && u < 0.82) return cream; // horizon
  const arc = Math.hypot(u - 0.5, v - 0.62);
  if (arc > 0.3 && arc < 0.34 && v < 0.62) return leaf;        // dagboog
  return green;
}
writeFileSync(join(out, 'icon-192.png'), png(192, pixel));
writeFileSync(join(out, 'icon-512.png'), png(512, pixel));
writeFileSync(join(out, 'apple-touch-icon.png'), png(180, pixel));
writeFileSync(join(out, 'icon.svg'), `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="22" fill="#2f6b4f"/><path d="M18 62A32 32 0 0 1 82 62" fill="none" stroke="#7cc39c" stroke-width="4"/><circle cx="50" cy="62" r="17" fill="#ffd36b"/><rect x="18" y="62" width="64" height="5" fill="#f5f2ea"/><rect x="0" y="67" width="100" height="33" fill="#2f6b4f"/></svg>`);
console.log('Iconen gemaakt in', out);
