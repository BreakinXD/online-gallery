// Visitors who are in the gallery at the same time: names, looks, the figures, and meeting each other through net.js.
// Used by gallery.html, after three.js. There is no server, so every browser checks what it receives from the others.
const VISITORS = (function () {
  'use strict';
  const LIMIT = 20;                             // people in one group, you included. The next one starts group 2

  // ---- Names ----
  let NOT_ALLOWED = /[^A-Za-z0-9\u00c0-\u024f\u0370-\u1fff\u3040-\ud7ff .'_-]/;                     // for browsers that cannot ask "is this a letter?"
  try { NOT_ALLOWED = new RegExp("[^\\p{L}\\p{M}\\p{Nd} .'_-]", 'u'); } catch (e) {}
  const RESERVED = /^(the)?(online)?(gallery)?(admin(istrator)?|moderator|mod|owner|staff|support|system|official|jury|judge|curator|host)(team)?[0-9]*$/;
  // Insults, written in rot13 so nobody has to read them here. First list: refused anywhere in a name. Second list: only as a whole word, because they also occur inside harmless names.
  const rot = s => s.replace(/[a-z]/g, c => String.fromCharCode((c.charCodeAt(0) - 84) % 26 + 97)).split(' ');
  const ANYWHERE = rot('shpx avttre avttn snttbg ovgpu juber cbea uvgyre crqbcuvyr nffubyr fyhg');
  const WORDS = rot('phag phagf qvpx qvpxf pbpx pbpxf fuvg encr encvfg snt xvxr fcvp puvax genaal ergneq anmv chffl gjng jnax crqb frk cravf');
  const LEET = {0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't'};
  const plain = s => { s = String(s).toLowerCase(); try { s = s.normalize('NFKD').replace(/[\u0300-\u036f]/g, ''); } catch (e) {} return s; };
  const tidy = s => { s = String(s == null ? '' : s); try { s = s.normalize('NFKC'); } catch (e) {} return s.replace(/\s+/g, ' ').trim(); };
  function nameProblem(raw) {                    // '' when the name is fine, otherwise a text for the visitor
    const n = tidy(raw), low = plain(n), read = low.replace(/[013457]/g, c => LEET[c]), letters = read.replace(/[ .'_-]/g, '');
    if (n.length < 2) return 'Type a name with at least 2 characters.';
    if (n.length > 16) return 'A name can have 16 characters at most.';
    if (NOT_ALLOWED.test(n)) return "Use only letters, numbers, spaces and . ' _ - in your name.";
    if (!/[^ .'_-]/.test(n)) return 'Use at least one letter or number in your name.';
    if (RESERVED.test(low.replace(/[ .'_-]/g, '')) || RESERVED.test(letters)) return 'This name is reserved for people who run the gallery. Choose another one.';
    if (ANYWHERE.some(w => letters.includes(w)) || WORDS.some(w => letters === w || read.split(/[ .'_-]+/).includes(w))) return 'Please choose a friendlier name.';
    return '';
  }
  const safeName = raw => nameProblem(raw) ? 'Guest' : tidy(raw);          // what we show for a name that came from someone else
  const sameName = n => plain(n).replace(/[ .'_-]/g, '');

  // ---- Looks. A look is one digit per part, for example "0120430". Only add choices at the end, or saved looks change. ----
  const PARTS = [
    {name: 'Skin', colors: ['#f6d7c3', '#e8b796', '#cf9468', '#a56a43', '#7a4a2e', '#4d2f20']},
    {name: 'Hair', choices: ['Short', 'Long', 'Bun', 'Curly', 'None']},
    {name: 'Hair colour', colors: ['#1f1a18', '#4b2f20', '#8a5a33', '#d9b36c', '#a63f22', '#b9b9b6', '#5866c9']},
    {name: 'Clothes', choices: ['Trousers', 'Skirt', 'Long coat']},
    {name: 'Top colour', colors: ['#e9e4d8', '#26262a', '#c8452f', '#e0a93b', '#4d8a62', '#2f6fb3', '#7b4f9e', '#d98aa0']},
    {name: 'Bottom colour', colors: ['#2b2d38', '#4d6385', '#8b8375', '#6b3f2e', '#39573f', '#d8d3c7', '#7d2e3c']},
    {name: 'Extra', choices: ['None', 'Glasses', 'Beret', 'Scarf']}
  ];
  const size = p => (p.colors || p.choices).length;
  const randomLook = () => PARTS.map(p => Math.floor(Math.random() * size(p))).join('');
  const safeLook = l => { l = /^\d{1,20}$/.test(l) ? String(l) : ''; return PARTS.map((p, i) => +l[i] < size(p) ? l[i] : 0).join(''); };

  // ---- Figures. Everything is one mesh with coloured corners, so a visitor costs one draw call, plus one for the name. ----
  function figure(look) {
    look = safeLook(look);
    const pick = i => PARTS[i].colors ? PARTS[i].colors[look[i]] : PARTS[i].choices[look[i]];
    const skin = pick(0), hair = pick(1), hairC = pick(2), clothes = pick(3), top = pick(4), bottom = pick(5), extra = pick(6), dark = '#1d1b1c';
    const pos = [], nor = [], col = [], sw = [];
    // swing: 1 or -1 for legs and arms, which turn around the height "joint" while walking
    function add(geo, color, x, y, z, swing, joint) {
      const g = geo.toNonIndexed(), c = new THREE.Color(color), p = g.attributes.position, n = g.attributes.normal;
      for (let i = 0; i < p.count; i++) { pos.push(p.getX(i) + x, p.getY(i) + y, p.getZ(i) + z); nor.push(n.getX(i), n.getY(i), n.getZ(i)); col.push(c.r, c.g, c.b); sw.push(swing || 0, joint || 0); }
      geo.dispose(); g.dispose();
    }
    const ball = (r, sx, sy, sz, a, b) => { const g = new THREE.SphereGeometry(r, a || 10, b || 7); g.scale(sx || 1, sy || 1, sz || 1); g.computeVertexNormals(); return g; };
    const turned = (pts, flat) => { const g = new THREE.LatheGeometry(pts.map(q => new THREE.Vector2(q[0], q[1])), 12); g.scale(1, 1, flat); g.computeVertexNormals(); return g; };
    // The figure looks towards -z
    const stride = clothes === 'Trousers' ? 1 : 0.45;                          // legs stay inside a skirt or coat
    [-1, 1].forEach(s => {
      add(new THREE.CylinderGeometry(0.068, 0.05, 0.8, 7, 1, true), clothes === 'Skirt' ? skin : bottom, s * 0.08, 0.45, 0, s * stride, 0.85);
      add(ball(0.065, 0.85, 0.65, 1.5, 8, 5), dark, s * 0.08, 0.045, -0.03, s * stride, 0.85);
      const arm = new THREE.CylinderGeometry(0.046, 0.036, 0.5, 7, 1, true); arm.rotateZ(s * 0.13);
      add(arm, top, s * 0.215, 1.13, 0, -s, 1.36);
      add(ball(0.052, 1, 1, 1, 7, 5), top, s * 0.183, 1.37, 0, -s, 1.36);
      add(ball(0.042, 0.9, 1.2, 0.9, 7, 5), skin, s * 0.25, 0.86, 0, -s, 1.36);
      add(ball(0.015, 1, 1.3, 0.6, 6, 4), dark, s * 0.045, 1.635, -0.119);
    });
    const long = clothes === 'Long coat';
    add(turned([[0.001, 0.8], [0.135, 0.81], [0.15, 0.92], [0.138, 1.06], [0.165, 1.24], [0.178, 1.35], [0.13, 1.43], [0.05, 1.465]], 0.66), top, 0, 0, 0);
    if (clothes === 'Skirt') add(turned([[0.225, 0.48], [0.2, 0.68], [0.143, 1.0], [0.138, 1.04]], 0.78), bottom, 0, 0, 0);
    if (long) add(turned([[0.2, 0.42], [0.185, 0.7], [0.156, 0.95], [0.145, 1.08]], 0.78), top, 0, 0, 0);
    add(new THREE.CylinderGeometry(0.045, 0.05, 0.12, 8, 1, true), skin, 0, 1.49, 0);
    add(ball(0.125, 0.94, 1.14, 1, 14, 10), skin, 0, 1.63, 0);
    add(ball(0.018, 0.8, 1, 1, 6, 4), skin, 0, 1.605, -0.125);
    if (hair !== 'None') {
      const cap = new THREE.SphereGeometry(0.138, 14, 6, 0, Math.PI * 2, 0, Math.PI * 0.52); cap.scale(0.97, 1.1, 1.02); cap.rotateX(0.5); cap.computeVertexNormals(); add(cap, hairC, 0, 1.645, 0.006);
      add(ball(0.12, 1.02, 0.95, 0.75), hairC, 0, 1.615, 0.055);
    }
    if (hair === 'Long') add(ball(0.13, 1.06, 1.5, 0.55), hairC, 0, 1.5, 0.082);
    if (hair === 'Bun') add(ball(0.06), hairC, 0, 1.79, 0.075);
    if (hair === 'Curly') [[0, 1.79, 0], [-0.08, 1.76, -0.04], [0.08, 1.76, -0.04], [-0.12, 1.69, 0.03], [0.12, 1.69, 0.03], [-0.07, 1.75, 0.08], [0.07, 1.75, 0.08], [-0.09, 1.6, 0.1], [0.09, 1.6, 0.1], [0, 1.66, 0.13]].forEach(q => add(ball(0.06, 1, 1, 1, 6, 5), hairC, q[0], q[1], q[2]));
    if (extra === 'Glasses') {
      [-1, 1].forEach(s => add(new THREE.TorusGeometry(0.031, 0.005, 4, 12), dark, s * 0.045, 1.635, -0.133));
      add(new THREE.BoxGeometry(0.03, 0.008, 0.008), dark, 0, 1.64, -0.133);
    }
    if (extra === 'Beret') { const b = ball(0.155, 1, 0.36, 1, 12, 7); b.rotateZ(0.2); add(b, '#8e2430', -0.02, 1.775, 0.02); add(ball(0.014, 1, 1.6, 1, 5, 4), '#8e2430', -0.03, 1.835, 0.02); }
    if (extra === 'Scarf') { const t = new THREE.TorusGeometry(0.07, 0.032, 6, 12); t.rotateX(Math.PI / 2); add(t, '#d8a02f', 0, 1.475, 0); add(new THREE.BoxGeometry(0.06, 0.26, 0.025), '#d8a02f', 0.05, 1.33, -0.122); }
    const g = new THREE.BufferGeometry(), put = (n, a, k) => g.setAttribute(n, new THREE.Float32BufferAttribute(a, k));
    put('position', pos, 3); put('normal', nor, 3); put('color', col, 3); put('sw', sw, 2);
    const swing = {value: 0}, m = new THREE.MeshLambertMaterial({color: 0xcccccc, vertexColors: true, side: THREE.DoubleSide});
    m.onBeforeCompile = s => {
      s.uniforms.uSwing = swing;
      s.vertexShader = 'attribute vec2 sw;\nuniform float uSwing;\n' + s.vertexShader.replace('#include <begin_vertex>',
        'float sa = sw.x * uSwing, sc = cos(sa), ss = sin(sa), sy = position.y - sw.y;\nvec3 transformed = vec3(position.x, sy * sc - position.z * ss + sw.y, sy * ss + position.z * sc);');
    };
    const mesh = new THREE.Mesh(g, m); mesh.userData.swing = swing; return mesh;
  }
  function nameTag(text) {
    const c = document.createElement('canvas'); c.width = 256; c.height = 64; const q = c.getContext('2d');
    q.font = 'bold 30px system-ui,sans-serif'; q.textAlign = 'center'; q.textBaseline = 'middle';
    const w = Math.min(244, q.measureText(text).width + 24); q.fillStyle = 'rgba(24,24,26,0.78)'; q.fillRect(128 - w / 2, 8, w, 48); q.fillStyle = '#fff'; q.fillText(text, 128, 33, 232);
    const s = new THREE.Sprite(new THREE.SpriteMaterial({map: new THREE.CanvasTexture(c), transparent: true})); s.scale.set(1, 0.25, 1); s.position.y = 2.05; return s;
  }
  function discard(o) { if (o.parent) o.parent.remove(o); if (o.isMesh) o.geometry.dispose(); if (o.material.map) o.material.map.dispose(); o.material.dispose(); }
  function portrait(renderer, look, canvas) {     // a still picture of a look, made with the gallery's own renderer, so it needs no second one
    const w = canvas.width * 2, h = canvas.height * 2, t = new THREE.WebGLRenderTarget(w, h), s = new THREE.Scene(), c = new THREE.PerspectiveCamera(24, w / h, 0.1, 20), f = figure(look), px = new Uint8Array(w * h * 4);
    const sun = new THREE.DirectionalLight(0xffffff, 0.5); sun.position.set(-1, 2, -2);
    s.background = new THREE.Color(0xd9dadc); f.rotation.y = 0.45; s.add(new THREE.AmbientLight(0xffffff, 0.9), sun, f); c.position.set(0, 1.15, -4.7); c.lookAt(0, 0.93, 0);
    renderer.setRenderTarget(t); renderer.render(s, c); renderer.readRenderTargetPixels(t, 0, 0, w, h, px); renderer.setRenderTarget(null); t.dispose(); discard(f);
    const big = document.createElement('canvas'), q = big.getContext('2d'); big.width = w; big.height = h; const img = q.createImageData(w, h);
    for (let y = 0; y < h; y++) img.data.set(px.subarray((h - 1 - y) * w * 4, (h - y) * w * 4), y * w * 4);
    q.putImageData(img, 0, 0); canvas.getContext('2d').drawImage(big, 0, 0, canvas.width, canvas.height);
  }

  // ---- Meeting the others: every browser connects to the others directly. ----
  // o: {config, room, name, look, where(): {x, z, y}, changed(), moved(group)}
  function meet(o) {
    const myId = Math.random().toString(36).slice(2, 10), now = () => performance.now();
    let room, seen, direct, knows, gone, since, group = 0, send, pass, lastKey = '', lastAt = 0, labels = '';
    const api = {name: o.name, look: safeLook(o.look), label: o.name, get group() { return group; }, list: () => list};
    let list = [];                               // who is shown: {id, label, look, x, z, y}
    const num = v => typeof v === 'number' && isFinite(v);
    const age = t => Math.max(0, Math.round((now() - t) / 100) / 10);
    const me = () => { const p = o.where(); return {i: myId, n: api.name, l: api.look, a: age(since), x: +p.x.toFixed(2), z: +p.z.toFixed(2), y: +p.y.toFixed(2)}; };
    // Oldest first. Everyone counts in the same order, so all browsers agree on who is too many and on who is the second "Ana".
    const order = (a, b) => a.since - b.since || (a.id < b.id ? -1 : 1);
    // For counting who is here: someone we are connected to, or someone at least two neighbours are connected to. So one cheater cannot make a gallery look full.
    const real = v => v.via === 'direct' || Object.values(knows).filter(k => k.includes(v.id)).length > 1;
    function refresh() {
      list = Object.values(seen).sort((a, b) => (a.via === 'relay') - (b.via === 'relay') || order(a, b)).slice(0, LIMIT - 1).sort(order);       // if there are too many, the ones we are connected to come first
      const count = Object.create(null);
      list.concat({id: myId, name: api.name, since}).sort(order).forEach(v => {
        const k = sameName(v.name), n = count[k] = (count[k] || 0) + 1, label = n > 1 ? v.name + ' (' + n + ')' : v.name;
        if (v.id === myId) api.label = label; else v.label = label;
      });
      const all = JSON.stringify([group, api.label, list.map(v => [v.id, v.label, v.look])]);
      if (all !== labels) { labels = all; o.changed(); }
    }
    function see(d, via) {                       // messages from others are never trusted
      if (!d || typeof d !== 'object' || !/^[a-z0-9]{1,12}$/.test(d.i) || d.i === myId || ![d.x, d.z, d.y].every(num) || Math.abs(d.x) > 500 || Math.abs(d.z) > 500 || Math.abs(d.y) > 1e6) return false;
      let v = seen[d.i];
      if (via === 'relay' && (gone[d.i] > now() || v && v.via === 'direct' && now() - v.seen < 3000)) return false;
      if (!v) {
        if (Object.keys(seen).length >= LIMIT * 2) {              // a direct visitor always goes before one we only heard about
          const r = via === 'direct' && Object.values(seen).find(q => q.via === 'relay'); if (!r) return false; delete seen[r.id];
        }
        v = seen[d.i] = {id: d.i, name: 'Guest', look: safeLook(''), since: now() - (num(d.a) ? Math.max(0, d.a) * 1000 : 0)};
      }
      if (v.raw !== d.n) { v.raw = d.n; v.name = safeName(d.n); }
      if (v.rawLook !== d.l) { v.rawLook = d.l; v.look = safeLook(d.l); }
      v.x = d.x; v.z = d.z; v.y = d.y; v.seen = now(); v.via = via; refresh(); return true;
    }
    function join(n) {
      if (room) room.leave();
      group = n; seen = Object.create(null); direct = {}; knows = {}; gone = Object.create(null); since = now(); lastKey = '';
      const r = room = Trystero.joinRoom(o.config, o.room + (n > 1 ? '-' + n : '')), pos = r.makeAction('pos'), rel = r.makeAction('rel');
      send = (d, to) => pos.send(d, to ? {target: to} : undefined).catch(() => {}); pass = (d, to) => rel.send(d, {target: to}).catch(() => {});
      pos.onMessage((d, c) => {
        const p = c.peerId, i = d && d.i; if (r !== room || direct[p] && direct[p] !== i) return;            // one connection is one visitor
        if (!direct[p] && Object.values(direct).includes(i)) return;                                         // and nobody can pose as someone else who is connected
        if (see(d, 'direct')) direct[p] = i;
      });
      rel.onMessage((d, c) => {                  // visitors a neighbour is connected to but we are not
        if (r !== room || !d || !Array.isArray(d.k) || !Array.isArray(d.v)) return;
        knows[c.peerId] = d.k.slice(0, LIMIT * 2); const mine = Object.values(direct);
        d.v.slice(0, LIMIT).forEach(v => { if (v && !mine.includes(v.i)) see(v, 'relay'); });
      });
      r.onPeerJoin(c => { if (r === room) send(me(), c.peerId); });
      r.onPeerLeave(c => { if (r !== room) return; const i = direct[c.peerId]; delete direct[c.peerId]; delete knows[c.peerId]; if (i) { gone[i] = now() + 15000; delete seen[i]; refresh(); } });
      refresh();
    }
    (function tell() {                           // my position: a few times a second when moving, once a second when still
      setTimeout(tell, Object.keys(seen || {}).length > 8 ? 250 : 150); if (!room) return;
      const m = me(), key = [m.x, m.z, m.y, m.l].join(); if (key === lastKey && now() - lastAt < 1000) return; lastKey = key; lastAt = now(); send(m);
    })();
    setInterval(() => {
      if (!room) return; const t = now(); let old = false;
      Object.values(seen).forEach(v => { if (t - v.seen > (v.via === 'relay' ? 6000 : 12000)) { delete seen[v.id]; old = true; } }); if (old) refresh();
      // Everyone who came before me fills this group: try the next one. Only just after arriving, so nobody is moved during a visit.
      if (t - since < 25000 && group < 50 && Object.values(seen).filter(v => order(v, {since, id: myId}) < 0 && real(v)).length >= LIMIT) { join(group + 1); if (o.moved) o.moved(group); return; }
      const mine = Object.values(direct).filter(i => seen[i]);                                               // tell each neighbour only about visitors they are not connected to
      Object.keys(direct).forEach(p => { const has = knows[p] || []; pass({k: mine, v: mine.filter(i => i !== direct[p] && !has.includes(i)).slice(0, LIMIT).map(i => { const v = seen[i]; return {i, n: v.name, l: v.look, a: age(v.since), x: v.x, z: v.z, y: v.y}; })}, p); });
    }, 600);
    api.wear = l => { api.look = safeLook(l); };
    api.links = () => Object.keys(direct).length;
    join(1);
    return api;
  }
  return {LIMIT, PARTS, nameProblem, tidy, randomLook, safeLook, figure, nameTag, discard, portrait, meet};
})();
