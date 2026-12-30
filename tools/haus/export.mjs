// Holt das Hausmodell (three.js-Seite) als Netze ins Spiel.
//   node tools/haus/export.mjs <Ordner des Hausmodells> <Ausgabeordner>
// Danach baut tools/haus/bake.gd daraus die Godot-Dateien unter welt/.
// Braucht Playwright. Eigene Änderungen gegenüber dem Modell: Türen stehen
// offen (sonst käme niemand durch), Muster haben die doppelte Auflösung,
// und CUT schneidet frei, was im Modell niemand sieht, aber im Weg steht.
import {createRequire} from 'module';
import http from 'http';
import fs from 'fs';
import path from 'path';
const require = createRequire(process.env.PLAYWRIGHT_DIR || '/opt/node-tools/');
const {chromium} = require('playwright');
const [src, out] = process.argv.slice(2);
const S = 10;            // 1 m im Haus = 10 m im Spiel
fs.mkdirSync(out, {recursive: true});

const swap = (t, a, b, name) => { if (!t.includes(a)) throw new Error('Stelle im Hausmodell nicht gefunden: ' + name); return t.split(a).join(b); };
function patched(file) {
  let t = fs.readFileSync(path.join(src, file), 'utf8');
  if (file === 'einrichtung.js') {
    // nur der Türstock, kein Blatt
    t = swap(t, " if(w==='Kw5')return;", " return;", 'Türblatt');
    t = t.replace(/^\/\/ .*$/gm, '');
  }
  if (file === 'haus.js') t = swap(t, "B.box('tuer',.6,1.52,11.88,11.94,-1.9,-.08);B.kugel('zink',1.42,11.97,-.95,.03)", '', 'Kellertür außen');
  if (file === 'einrichtung.js' || file === 'aussen.js')
    t = t.split("c.width=c.height=512;const g=c.getContext('2d');").join("c.width=c.height=1024;const g=c.getContext('2d');g.scale(2,2);");
  return t;
}
const srv = http.createServer((q, r) => {
  const f = q.url === '/' ? 'index.html' : q.url.slice(1).split('?')[0];
  if (!/^[\w./]+$/.test(f) || f.includes('..') || !fs.existsSync(path.join(src, f))) { r.statusCode = 404; return r.end(); }
  r.setHeader('content-type', f.endsWith('html') ? 'text/html' : 'text/javascript');
  r.end(patched(f));
}).listen(0);
const port = srv.address().port;
const b = await chromium.launch({args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']});
const page = await b.newPage();
page.on('pageerror', e => { console.error('Seite:', e.message); process.exitCode = 1; });
await page.route(u => !u.href.startsWith('http://localhost'), r => r.abort());
await page.goto(`http://localhost:${port}/`);
await page.waitForFunction(() => !document.getElementById('load'), {timeout: 90000});

const meta = await page.evaluate(() => {
  const names = new Map(Object.entries(MAT).map(([k, v]) => [v, k])), sc = window.__m.sc;
  sc.updateMatrixWorld(true);
  const kids = sc.children.filter(c => { let n = 0; c.traverse(o => n += o.isMesh ? 1 : 0); return n; });
  // Reihenfolge aus index.html: Gelände, Carport, Umgebung, Nachbar, Haus
  const zoneOf = new Map(['gelaende', 'carport', 'garten', 'nachbar', 'haus'].map((z, i) => [kids[i], z]));
  const list = window.__list = [], mats = {}, tex = window.__tex = {};
  const walk = (o, zone) => {
    if (['htauf', 'htzu'].includes(o.name)) return;      // Hüttentür: offen, ohne Blatt
    if (o.name === 'huette' || o.name === 'hdach' || o.name === 'hinhalt') zone = o.name;
    if (o.isMesh) {
      const m = o.material, k = names.get(m) || 'x' + m.id, g = o.geometry.toNonIndexed ? (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry) : o.geometry;
      if (!mats[k]) {
        const c = m.color.clone().convertLinearToSRGB();
        mats[k] = {color: [c.r, c.g, c.b], rough: m.roughness ?? 1, alpha: m.transparent ? m.opacity : 1, cut: m.alphaTest || 0, light: m.type === 'MeshBasicMaterial', tex: !!m.map};
        if (m.map) { tex[k] = m.map; const q = m.map; q.updateMatrix(); mats[k].uv = [...q.matrix.elements]; mats[k].see = m.transparent || m.alphaTest > 0; }
      }
      const p = g.attributes.position, a = new Float32Array(p.count * 3), v = new T.Vector3();
      for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i).applyMatrix4(o.matrixWorld); a[i * 3] = v.x; a[i * 3 + 1] = v.y; a[i * 3 + 2] = v.z; }
      const u = g.attributes.uv ? new Float32Array(g.attributes.uv.array) : null;
      list.push({zone, mat: k, n: p.count, pos: a, uv: u});
      return;
    }
    o.children.forEach(c => walk(c, zone));
  };
  for (const c of kids) {
    const z = zoneOf.get(c);
    if (z !== 'haus') { walk(c, z); continue; }
    const u = c.userData;
    for (const e of 'KEOD') for (const q of u[e].children) walk(q, q.name === 'm' ? 'm' + e : 's' + e);
    walk(u.dach, 'dach');
  }
  // Raumnamen und Höhen für Karte und Ortsanzeige
  const rooms = {};
  for (const e of 'KEOD') rooms[e] = {boden: EB[e].f, raeume: DATEN.bestand[e].rooms.map(r => r.slice(0, 3)), waende: DATEN.bestand[e].walls.map(w => w.slice(0, 6)), tueren: DATEN.bestand[e].doors};
  const hoehe = []; for (let y = -4; y <= 35; y += .5) for (let x = -5.5; x <= 9; x += .5) hoehe.push(+gz(x, y).toFixed(3));
  return {mats, rooms, hoehe, n: list.length};
});
console.log(meta.n, 'Netze,', Object.keys(meta.mats).length, 'Materialien');

const b64 = f => page.evaluate(f);
const grab = async i => {
  const r = await page.evaluate(i => {
    const e = window.__list[i], enc = a => { const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength); let s = ''; for (let q = 0; q < u.length; q += 32768) s += String.fromCharCode(...u.subarray(q, q + 32768)); return btoa(s); };
    return {zone: e.zone, mat: e.mat, n: e.n, pos: enc(e.pos), uv: e.uv && enc(e.uv)};
  }, i);
  const dec = s => { const q = Buffer.from(s, 'base64'); return new Float32Array(q.buffer.slice(q.byteOffset, q.byteOffset + q.length)); };
  return {zone: r.zone, mat: r.mat, n: r.n, pos: dec(r.pos), uv: r.uv ? dec(r.uv) : null};
};

// Quader [x0, x1, y0, y1, z0, z1] in Haus-Metern, deren Inhalt wegfällt
const CUT = {
  gelaende: [[.12, 9.05, .25, 11.9, -2.6, .1]],       // Gelände im Keller
  sE: [[6.70, 6.80, 1.68, 2.40, .192, 2.12]],         // Wand hinter der Kellertür
};
function cut(m, boxes) {
  const w = m.uv ? 5 : 3;
  let list = [];
  for (let t = 0; t < m.n / 3; t++) list.push([0, 1, 2].map(j => { const i = t * 3 + j; return [m.pos[i * 3], m.pos[i * 3 + 1], m.pos[i * 3 + 2], ...(m.uv ? [m.uv[i * 2], m.uv[i * 2 + 1]] : [])]; }));
  for (const [x0, x1, y0, y1, z0, z1] of boxes) {
    const planes = [[0, 1, x0], [0, -1, -x1], [1, 1, z0], [1, -1, -z1], [2, 1, -y1], [2, -1, y0]], next = [];
    const lo = [x0, z0, -y1], hi = [x1, z1, -y0];
    for (const tri of list) {
      if ([0, 1, 2].some(a => tri.every(v => v[a] <= lo[a]) || tri.every(v => v[a] >= hi[a]))) { next.push(tri); continue; }
      let rest = tri;                                  // Vieleck, das noch im Quader sein kann
      for (const [a, sg, d] of planes) {
        const f = v => v[a] * sg - d, inn = [], ausser = [];
        rest.forEach((v, i) => { const q = rest[(i + 1) % rest.length], fv = f(v), fq = f(q); (fv >= 0 ? inn : ausser).push(v); if (fv * fq < 0) { const k = fv / (fv - fq), n = v.map((e, j) => e + (q[j] - e) * k); inn.push(n); ausser.push(n); } });
        for (let i = 1; i + 1 < ausser.length; i++) next.push([ausser[0], ausser[i], ausser[i + 1]]);
        rest = inn; if (rest.length < 3) break;
      }
    }
    list = next;
  }
  m.n = list.length * 3; m.pos = new Float32Array(list.flatMap(t => t.flatMap(v => v.slice(0, 3)))); if (w > 3) m.uv = new Float32Array(list.flatMap(t => t.flatMap(v => v.slice(3))));
}

// ---------- zerlegen: Einzelteile, Räume, weiche Normalen ----------
const groups = new Map();   // Zone|Zelle|Größe|Material -> Ecken
const solid = new Map();    // Zone|Zelle -> Dreiecke für die Physik
const SOFT = Math.cos(42 * Math.PI / 180);
const LEAF = new Set(['laub', 'zweig', 'graskl', 'hort', 'hortO', 'beere', 'feuer', 'salbei', 'erika', 'blattH', 'blattD', 'gras', 'rhodo', 'rhodoG', 'stoff', 'stoffW', 'licht', 'seil', 'gruenF', 'folieK', 'netzS', 'florG', 'florH', 'florD', 'flor', 'teppH', 'teppG', 'rosaF']);
let tris = 0, phys = 0;
for (let li = 0; li < meta.n; li++) {
  const m = await grab(li); if (CUT[m.zone]) cut(m, CUT[m.zone]);
  const nt = m.n / 3, P = m.pos, inside = /^m[KEOD]$|^hinhalt$/.test(m.zone);
  const id = new Int32Array(m.n), seen = new Map();
  for (let i = 0; i < m.n; i++) { const k = Math.round(P[i * 3] * 5000) + ',' + Math.round(P[i * 3 + 1] * 5000) + ',' + Math.round(P[i * 3 + 2] * 5000); let q = seen.get(k); if (q === undefined) seen.set(k, q = seen.size); id[i] = q; }
  const par = Int32Array.from({length: seen.size}, (_, i) => i), find = a => { while (par[a] !== a) a = par[a] = par[par[a]]; return a; };
  for (let t = 0; t < nt; t++) { const a = find(id[t * 3]), c = find(id[t * 3 + 1]); par[c] = a; par[find(id[t * 3 + 2])] = find(a); }
  // Flächen: Normale (three: gegen den Uhrzeiger)
  const F = new Float64Array(nt * 4), at = Array.from({length: seen.size}, () => []);
  for (let t = 0; t < nt; t++) {
    const a = t * 9, ux = P[a + 3] - P[a], uy = P[a + 4] - P[a + 1], uz = P[a + 5] - P[a + 2], vx = P[a + 6] - P[a], vy = P[a + 7] - P[a + 1], vz = P[a + 8] - P[a + 2];
    const x = uy * vz - uz * vy, y = uz * vx - ux * vz, z = ux * vy - uy * vx, l = Math.hypot(x, y, z);
    if (l > 1e-12) { F.set([x / l, y / l, z / l, l], t * 4); for (let j = 0; j < 3; j++) at[id[t * 3 + j]].push(t); }
  }
  const box = new Map();
  for (let i = 0; i < m.n; i++) { const r = find(id[i]); let q = box.get(r); if (!q) box.set(r, q = [9e9, 9e9, 9e9, -9e9, -9e9, -9e9]); for (let j = 0; j < 3; j++) { const v = P[i * 3 + j]; if (v < q[j]) q[j] = v; if (v > q[j + 3]) q[j + 3] = v; } }
  for (let t = 0; t < nt; t++) {
    if (!F[t * 4 + 3]) continue;
    const q = box.get(find(id[t * 3])), size = Math.max(q[3] - q[0], q[4] - q[1], q[5] - q[2]);
    // Große Netze (Wände, Gelände) nach Dreiecksmitte teilen, Dinge als Ganzes.
    const whole = size < 5, cx = whole ? (q[0] + q[3]) / 2 : (P[t * 9] + P[t * 9 + 3] + P[t * 9 + 6]) / 3, cz = whole ? (q[2] + q[5]) / 2 : (P[t * 9 + 2] + P[t * 9 + 5] + P[t * 9 + 8]) / 3;
    const cell = /^s|dach|carport|nachbar|gelaende/.test(m.zone) ? 'alles' : Math.floor(cx / 4.7) + '_' + Math.floor(-cz / 4.3);
    const big = !inside || size > .5 ? 'g' : size > .12 ? 'm' : 'k';
    const key = [m.zone, cell, big, m.mat].join('|');
    let g = groups.get(key); if (!g) groups.set(key, g = {v: new Map(), pos: [], nor: [], uv: [], idx: []});
    const nrm = [0, 1, 2].map(j => { let x = 0, y = 0, z = 0; for (const o of at[id[t * 3 + j]]) if (F[o * 4] * F[t * 4] + F[o * 4 + 1] * F[t * 4 + 1] + F[o * 4 + 2] * F[t * 4 + 2] > SOFT) { const w = F[o * 4 + 3]; x += F[o * 4] * w; y += F[o * 4 + 1] * w; z += F[o * 4 + 2] * w; } const l = Math.hypot(x, y, z) || 1; return [x / l, y / l, z / l]; });
    for (const j of [0, 2, 1]) {   // Godot: im Uhrzeigersinn
      const i = t * 3 + j, p = [P[i * 3] * S, P[i * 3 + 1] * S, P[i * 3 + 2] * S], n = nrm[j], w = m.uv ? [m.uv[i * 2], 1 - m.uv[i * 2 + 1]] : [0, 0];
      const k = p.map(v => Math.round(v * 500)).join() + '|' + n.map(v => Math.round(v * 60)).join() + '|' + w.map(v => Math.round(v * 2000)).join();
      let e = g.v.get(k); if (e === undefined) { g.v.set(k, e = g.v.size); g.pos.push(...p); g.nor.push(...n); g.uv.push(...w); }
      g.idx.push(e);
    }
    tris++;
    // Physik: ohne Laub, Stoffe und Krümel
    if (LEAF.has(m.mat) || size < .05 || meta.mats[m.mat].light) continue;
    if (/^rinde/.test(m.mat) && size < .6) continue;
    const pk = m.zone + '|' + cell; let c = solid.get(pk); if (!c) solid.set(pk, c = []);
    for (const j of [0, 2, 1]) for (let e = 0; e < 3; e++) c.push(P[(t * 3 + j) * 3 + e] * S);
    phys++;
  }
}
// ---------- schreiben: eine Datei mit Zahlen, eine mit dem Verzeichnis ----------
const parts = [], dir = {meshes: [], solid: [], mats: meta.mats, rooms: meta.rooms, hoehe: meta.hoehe}; let off = 0;
const put = a => { const q = Buffer.from(a.buffer, a.byteOffset, a.byteLength); parts.push(q); const r = [off, q.length]; off += q.length; return r; };
for (const [k, g] of [...groups].sort((a, c) => a[0] < c[0] ? -1 : 1)) { const [zone, cell, size, mat] = k.split('|'); dir.meshes.push({zone, cell, size, mat, pos: put(Float32Array.from(g.pos)), nor: put(Float32Array.from(g.nor)), uv: meta.mats[mat].tex ? put(Float32Array.from(g.uv)) : null, idx: put(Int32Array.from(g.idx))}); }
for (const [k, c] of solid) { const [zone, cell] = k.split('|'); dir.solid.push({zone, cell, tri: put(Float32Array.from(c))}); }
fs.writeFileSync(path.join(out, 'netze.bin'), Buffer.concat(parts));
fs.writeFileSync(path.join(out, 'netze.json'), JSON.stringify(dir));
for (const k of Object.keys(meta.mats)) if (meta.mats[k].tex) {
  const d = await page.evaluate(k => { const c = window.__tex[k].image; return c.toDataURL('image/webp', .86); }, k);
  fs.writeFileSync(path.join(out, k + '.webp'), Buffer.from(d.split(',')[1], 'base64'));
}
console.log(tris, 'Dreiecke sichtbar,', phys, 'für die Physik,', groups.size, 'Netze,', (off / 1e6).toFixed(1), 'MB');
await b.close(); srv.close();
