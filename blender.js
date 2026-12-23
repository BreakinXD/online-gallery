// Spaces made in Blender: reads an exported .glb, finds what has a special name, and lets visitors walk on its floors, stairs and ramps.
// Used by gallery.html and editor.html, after three.js and GLTFLoader.js.
//   Start...      an empty: where visitors begin. They look along its green arrow (Y)
//   Speaker...    an empty becomes a speaker. An object with this name keeps its own shape and makes the sound
//   Art..., Work..., Painting..., Photo..., Video..., Sculpture...   an object that visitors can click, with a label
//   Sky...        background only: no walking on it, and it does not count for the size
//   Through...    visitors can walk through it (plants, curtains)
const BLENDER = (function () {
  'use strict';
  const STEP = 0.45, TALL = 1.75, R = 0.3, FLAT = 0.6;      // metres: the highest step, how tall and how wide visitors are. FLAT: how level a surface must be to stand on it
  const word = (o, re) => { for (; o; o = o.parent) if (re.test(o.name)) return true; return false; };
  const SKY = /^sky/i, THROUGH = /^through/i, WORK = /^(art|work|painting|photo|video|sculpture)[ _.:-]*(.*)$/i;
  const nice = t => t.replace(/_/g, ' ').replace(/\s?\.?\d{3}$/, '').trim();       // Blender adds .001 to names that are used twice

  // ---- Walking: all triangles, sorted into squares of one metre so only the near ones are checked ----
  function ground() {
    const T = [], cells = new Map(), big = [], key = (i, j) => i * 100003 + j;
    function triangle(a, b, c) {
      const ux = b.x - a.x, uy = b.y - a.y, uz = b.z - a.z, vx = c.x - a.x, vy = c.y - a.y, vz = c.z - a.z, nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, l = Math.hypot(nx, ny, nz);
      if (!(l > 1e-9)) return;
      const n = T.length; T.push({p: [a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z], up: Math.abs(ny / l), y0: Math.min(a.y, b.y, c.y), y1: Math.max(a.y, b.y, c.y)});
      const i0 = Math.floor(Math.min(a.x, b.x, c.x) - R), i1 = Math.floor(Math.max(a.x, b.x, c.x) + R), j0 = Math.floor(Math.min(a.z, b.z, c.z) - R), j1 = Math.floor(Math.max(a.z, b.z, c.z) + R);
      if ((i1 - i0 + 1) * (j1 - j0 + 1) > 4000) { big.push(n); return; }
      for (let i = i0; i <= i1; i++) for (let j = j0; j <= j1; j++) { const k = key(i, j), s = cells.get(k); if (s) s.push(n); else cells.set(k, [n]); }
    }
    const near = (x, z) => (cells.get(key(Math.floor(x), Math.floor(z))) || []).concat(big);
    // The height of the floor under this point: the highest one that someone whose feet are at this height can step on. null: there is none
    function floor(x, z, feet) {
      let best = null;
      for (const n of near(x, z)) {
        const t = T[n]; if (t.up < FLAT || t.y0 > feet + STEP) continue;
        const [ax, ay, az, bx, by, bz, cx, cy, cz] = t.p, d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz); if (Math.abs(d) < 1e-9) continue;
        const u = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d, v = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d, w = 1 - u - v;
        if (u < -1e-6 || v < -1e-6 || w < -1e-6) continue;
        const y = u * ay + v * by + w * cy; if (y <= feet + STEP && (best === null || y > best)) best = y;
      }
      return best;
    }
    // How far someone who stands here must be moved to be free of the nearest wall. null: nothing is in the way
    function push(x, z, feet) {
      const lo = feet + STEP, hi = feet + TALL; let best = R, out = null;
      for (const n of near(x, z)) {
        const t = T[n]; if (t.y1 <= lo || t.y0 >= hi) continue;
        let poly = [[t.p[0], t.p[1], t.p[2]], [t.p[3], t.p[4], t.p[5]], [t.p[6], t.p[7], t.p[8]]];
        for (const [h, s] of [[lo, 1], [hi, -1]]) {         // only the part between the knees and the head counts
          const q = [];
          poly.forEach((a, i) => { const b = poly[(i + 1) % poly.length], da = (a[1] - h) * s, db = (b[1] - h) * s; if (da >= 0) q.push(a); if (da * db < 0) { const k = da / (da - db); q.push([a[0] + (b[0] - a[0]) * k, h, a[2] + (b[2] - a[2]) * k]); } });
          poly = q;
        }
        if (!poly.length) continue;
        let sign = 0, inside = t.up > 0.05;
        poly.forEach((a, i) => {
          const b = poly[(i + 1) % poly.length], ex = b[0] - a[0], ez = b[2] - a[2], len = ex * ex + ez * ez, k = len ? Math.max(0, Math.min(1, ((x - a[0]) * ex + (z - a[2]) * ez) / len)) : 0;
          const dx = x - a[0] - ex * k, dz = z - a[2] - ez * k, d = Math.hypot(dx, dz), side = ex * (z - a[2]) - ez * (x - a[0]);
          if (len > 1e-12) { if (sign && side * sign < 0) inside = false; if (side) sign = Math.sign(side); }
          if (d < best) { best = d; out = d > 1e-6 ? {x: dx / d * (R - d), z: dz / d * (R - d)} : {x: 0, z: 0, stuck: true}; }
        });
        if (inside) return {x: 0, z: 0, stuck: true};
      }
      return out;
    }
    // Where someone ends up who wants to go to x, z: {x, z, y}, or null when they cannot. other(x, z): a floor that is not part of the Blender space
    function walk(x, z, feet, other) {
      for (let i = 0; i < 4; i++) { const p = push(x, z, feet); if (!p) break; if (p.stuck || i === 3) return null; x += p.x * 1.001; z += p.z * 1.001; }
      let y = floor(x, z, feet); const o = other ? other(x, z) : null; if (o !== null && o <= feet + STEP && (y === null || o > y)) y = o;
      return y === null ? null : {x, z, y};
    }
    // The walls as lines, at chest height above this floor: for the map, for paintings to snap to, and to muffle sound
    function lines(y) {
      const out = [], h = y + 1.3;
      T.forEach(t => {
        if (t.up > 0.5 || t.y0 > h || t.y1 < h) return; const c = [];
        for (let i = 0; i < 3; i++) { const a = i * 3, b = (i + 1) % 3 * 3, da = t.p[a + 1] - h, db = t.p[b + 1] - h; if (da * db < 0 || da === 0 && db !== 0) { const k = da / (da - db); c.push([t.p[a] + (t.p[b] - t.p[a]) * k, t.p[a + 2] + (t.p[b + 2] - t.p[a + 2]) * k]); } }
        if (c.length > 1 && Math.hypot(c[0][0] - c[1][0], c[0][1] - c[1][1]) > 0.03) out.push([c[0][0], c[0][1], c[1][0], c[1][1]]);
      });
      return out.length > 4000 ? out.sort((a, b) => Math.hypot(b[0] - b[2], b[1] - b[3]) - Math.hypot(a[0] - a[2], a[1] - a[3])).slice(0, 4000) : out;
    }
    function add(mesh) {
      const g = mesh.geometry, p = g.attributes.position, ix = g.index, n = ix ? ix.count : p.count, v = [0, 1, 2].map(() => new THREE.Vector3());
      for (let i = 0; i + 2 < n; i += 3) { v.forEach((q, k) => q.fromBufferAttribute(p, ix ? ix.getX(i + k) : i + k).applyMatrix4(mesh.matrixWorld)); triangle(...v); }
    }
    return {add, floor, push, walk, lines, count: () => T.length};
  }

  // ---- Reading a file ----
  // Takes a loaded .glb apart: what is solid, and what has a special name. Positions are the ones in the file, times and turns in radians
  function survey(gltf) {
    const scene = gltf.scene, found = {solid: [], works: [], speakers: [], lamps: [], start: null, sky: [], animated: (gltf.animations || []).length > 0};
    scene.updateMatrixWorld(true);
    const moving = new Set(); (gltf.animations || []).forEach(c => c.tracks.forEach(t => moving.add(t.name.split('.')[0])));
    const moves = o => { for (; o; o = o.parent) if (moving.has(o.name) || moving.has(o.uuid)) return true; return false; };
    const at = o => { const p = o.getWorldPosition(new THREE.Vector3()); return {x: p.x, y: p.y, z: p.z}; }, gone = [];
    const hasMesh = o => { let m = false; o.traverse(q => { m = m || q.isMesh; }); return m; };
    scene.traverse(o => {
      if (o.isLight) { if (o.isPointLight || o.isSpotLight) found.lamps.push(Object.assign(at(o), {name: o.parent && o.parent !== scene ? o.parent.name : o.name, color: '#' + o.color.clone().convertLinearToSRGB().getHexString(), power: o.intensity})); gone.push(o); return; }
      if (o.isCamera) { gone.push(o); return; }
      if (/^start/i.test(o.name) && !found.start) { const d = new THREE.Vector3(0, 0, -1).applyQuaternion(o.getWorldQuaternion(new THREE.Quaternion())); found.start = Object.assign(at(o), {turn: Math.atan2(-d.x, -d.z)}); gone.push(o); return; }
      if (/^speaker/i.test(o.name) && !(o.parent && /^speaker/i.test(o.parent.name))) { const shape = hasMesh(o), box = shape && new THREE.Box3().setFromObject(o), c = shape && box.getCenter(new THREE.Vector3()); found.speakers.push(Object.assign(shape ? {x: c.x, y: box.min.y, z: c.z} : at(o), {name: o.name, shape})); }
      if (WORK.test(o.name) && hasMesh(o) && !(o.parent && word(o.parent, WORK))) {
        const m = WORK.exec(o.name), box = new THREE.Box3().setFromObject(o), c = box.getCenter(new THREE.Vector3()), s = box.getSize(new THREE.Vector3()), kind = m[1].toLowerCase();
        let mat = null; o.traverse(q => { if (!mat && q.isMesh) { const l = [].concat(q.material); mat = l.find(x => x.map || x.emissiveMap) || null; } });
        found.works.push({node: o.name, kind, title: nice(m[2]) || 'Untitled', info: o.userData || {}, x: c.x, y: c.y, z: c.z, h: s.y, image: mat && (mat.map || mat.emissiveMap).image, flat: Math.min(s.x, s.y, s.z) < 0.25 * Math.max(s.x, s.y, s.z)});
      }
      if (o.isMesh) { if (word(o, SKY)) found.sky.push(o); else if (!word(o, THROUGH) && !moves(o)) found.solid.push(o); }
    });
    gone.forEach(o => { if (o.parent) o.parent.remove(o); });
    const box = new THREE.Box3(); found.solid.forEach(m => box.expandByObject(m)); found.box = box;
    return found;
  }
  // Materials that are light enough for weak computers, in the same colours as the rest of the gallery. pixel: light every pixel, not only the corners
  function repaint(scene, baked, pixel, aniso) {
    const done = new Map();
    const paint = old => {
      if (done.has(old)) return done.get(old);
      [old.map, old.emissiveMap].forEach(t => { if (t) { t.encoding = THREE.LinearEncoding; t.anisotropy = aniso || 1; t.needsUpdate = true; } });
      const c = old.color ? old.color.clone().convertLinearToSRGB() : new THREE.Color(1, 1, 1), e = old.emissive ? old.emissive.clone().convertLinearToSRGB() : new THREE.Color(0, 0, 0);
      const all = {side: old.side, vertexColors: old.vertexColors, transparent: old.transparent, opacity: old.opacity, alphaTest: old.alphaTest, depthWrite: old.depthWrite}; let m;
      if (baked || old.isMeshBasicMaterial) m = new THREE.MeshBasicMaterial(Object.assign(all, !old.map && old.emissiveMap ? {map: old.emissiveMap, color: e} : {map: old.map, color: c}));
      else { Object.assign(all, {map: old.map, color: c, emissive: e, emissiveMap: old.emissiveMap}); m = pixel ? new THREE.MeshPhongMaterial(Object.assign(all, {specular: 0, shininess: 1})) : new THREE.MeshLambertMaterial(all); }
      m.skinning = old.skinning; done.set(old, m); return m;
    };
    const coloured = new Set();
    scene.traverse(o => {
      if (!o.isMesh) return;
      o.material = Array.isArray(o.material) ? o.material.map(paint) : paint(o.material);
      const a = o.geometry.attributes.color;
      if (a && !coloured.has(a)) { coloured.add(a); const k = a.array instanceof Uint16Array ? 65535 : a.array instanceof Uint8Array ? 255 : 1, f = new Float32Array(a.count * 3); for (let i = 0; i < a.count; i++) ['getX', 'getY', 'getZ'].forEach((n, j) => { f[i * 3 + j] = Math.pow(Math.max(0, a[n](i) / k), 1 / 2.2); }); o.geometry.setAttribute('color', new THREE.BufferAttribute(f, 3)); }
    });
  }
  // A place to begin when the file has none: the free spot closest to the middle
  function spot(g, box) {
    const cx = (box.min.x + box.max.x) / 2, cz = (box.min.z + box.max.z) / 2, reach = Math.max(box.max.x - box.min.x, box.max.z - box.min.z) / 2;
    for (let i = 0; i < 1500; i++) {
      const r = reach * Math.sqrt(i / 1500), a = i * 2.4, x = cx + Math.sin(a) * r, z = cz + Math.cos(a) * r;
      for (let y = box.min.y; y <= box.max.y; y += 0.4) { const f = g.floor(x, z, y); if (f !== null && !g.push(x, z, f)) return {x, y: f, z, turn: 0}; }
    }
    return null;
  }
  return {ground, survey, repaint, spot, STEP};
})();
