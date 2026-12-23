// Checks and shrinks files before they are used. Used by editor.html, works.html and my.html.
'use strict';
const kb = n => n > 1e6 ? (n / 1e6).toFixed(1) + ' MB' : Math.max(1, Math.round(n / 1e3)) + ' KB';
const slug = n => n.replace(/\.[^.]+$/, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'file';
const extOf = n => (n.match(/\.([^.]+)$/) || [0, ''])[1].toLowerCase();
const TYPES = {jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp', gif: 'image/gif', mp4: 'video/mp4', m4v: 'video/mp4', webm: 'video/webm', mov: 'video/quicktime', mp3: 'audio/mpeg', ogg: 'audio/ogg', m4a: 'audio/mp4', wav: 'audio/wav', glb: 'model/gltf-binary'};
async function resizeImage(file, max = 1600) {
  const bmp = await createImageBitmap(file), k = Math.min(1, max / Math.max(bmp.width, bmp.height)), w = Math.round(bmp.width * k), h = Math.round(bmp.height * k);
  const c = document.createElement('canvas'); c.width = w; c.height = h; const q = c.getContext('2d'); q.fillStyle = '#fff'; q.fillRect(0, 0, w, h); q.drawImage(bmp, 0, 0, w, h);
  return {w, h, blob: await new Promise(res => c.toBlob(res, 'image/jpeg', 0.85))};
}
// Checks a file and makes it lighter: which folder it belongs in, its new name, its content, and a note about its size
// space: a whole space made in Blender, which may be larger and keeps sharper textures
async function prepareFile(file, space) {
  const ext = extOf(file.name); let folder, blob = file, name = slug(file.name) + '.' + ext, note = '';
  if (file.type.startsWith('image/') || ['jpg', 'jpeg', 'png', 'webp', 'gif'].includes(ext)) {
    folder = 'art'; const r = await resizeImage(file); blob = r.blob; name = slug(file.name) + '.jpg'; note = r.w + ' x ' + r.h + ', ' + kb(blob.size);
  } else if (file.type.startsWith('video/') || ['mp4', 'webm', 'mov', 'm4v'].includes(ext)) {
    if (file.size > 25e6) throw new Error('This video is ' + kb(file.size) + '. Files over 25 MB cannot be uploaded, and big videos are slow for visitors. Compress it first (for example with HandBrake, preset "Fast 720p30"), then add it again.');
    folder = 'video'; note = file.size > 20e6 ? 'large video, ' + kb(file.size) + '. Under about 20 MB loads faster' : kb(file.size);
    if (ext === 'mov') note += '. MP4 (H.264) plays on every browser, MOV may not';
  } else if (ext === 'glb') {
    if (file.size > (space ? 80e6 : 20e6)) throw new Error('This model is ' + kb(file.size) + ', which is too heavy for weak computers. Use a simpler model (under about 5 MB).');
    await checkGlb(file); folder = 'models'; const r = await shrinkGlb(file, space ? 2048 : 1024); blob = r.blob; if (blob.size > 25e6) throw new Error('This file is still ' + kb(blob.size) + ' after shrinking its pictures, and 25 MB is the most that can be stored. Use fewer triangles or smaller textures.'); note = r.changed ? 'textures shrunk, ' + kb(file.size) + ' to ' + kb(blob.size) : kb(file.size);
    if (blob.size > 5e6) note += '. Over 5 MB loads slowly on weak computers';
  }
  else if (file.type.startsWith('audio/') || ['mp3', 'ogg', 'm4a', 'wav'].includes(ext)) { if (file.size > 25e6) throw new Error('This music file is ' + kb(file.size) + '. Files over 25 MB cannot be uploaded. Use a smaller MP3.'); folder = 'music'; note = file.size > 8e6 ? 'large file, ' + kb(file.size) : kb(file.size); }
  else if (ext === 'blend') throw new Error('A .blend file only opens in Blender. In Blender choose File, Export, glTF 2.0, format "glTF Binary (.glb)", and add that file here.');
  else throw new Error('This kind of file is not supported (use an image, MP4 video, .glb model or MP3).');
  return {folder, name, blob, note};
}
// The name a file gets in online storage: a fingerprint of its content, so the same file is never stored twice
async function storedName(blob, ext) {
  return [...new Uint8Array(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()))].slice(0, 20).map(b => b.toString(16).padStart(2, '0')).join('') + '.' + ext;
}

// ---- 3D models: shrinks the textures inside (a 4096 pixel texture needs about 64 MB of graphics memory) ----
async function checkGlb(blob) {                 // a model must be one complete file, so it can never make a visitor's browser load something from another website
  const buf = await blob.arrayBuffer(), dv = new DataView(buf);
  if (buf.byteLength < 20 || dv.getUint32(0, true) !== 0x46546C67) throw new Error('This is not a .glb model. Export it as glTF Binary (.glb).');
  const json = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 20, dv.getUint32(12, true))));
  if ((json.extensionsUsed || []).some(x => /draco|meshopt|basisu/i.test(x))) throw new Error('This model is compressed in a way the gallery cannot read. Export it again from Blender with Compression off.');
  if ([...json.buffers || [], ...json.images || []].some(x => x.uri && !/^data:/.test(x.uri))) throw new Error('This model needs extra files from another place. Export it again as one .glb file with everything inside.');
}
async function shrinkGlb(blob, maxPx = 1024) {
  const buf = await blob.arrayBuffer(), dv = new DataView(buf);
  if (dv.getUint32(0, true) !== 0x46546C67) return {blob, changed: false};
  const jl = dv.getUint32(12, true), json = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 20, jl)));
  const binLen = dv.getUint32(20 + jl, true), bin = new Uint8Array(buf, 20 + jl + 8, binLen), repl = {};
  for (const im of json.images || []) {
    if (im.bufferView === undefined) continue;
    const bv = json.bufferViews[im.bufferView], o = bv.byteOffset || 0, bmp = await createImageBitmap(new Blob([bin.slice(o, o + bv.byteLength)], {type: im.mimeType}));
    if (Math.max(bmp.width, bmp.height) <= maxPx) continue;
    const k = maxPx / Math.max(bmp.width, bmp.height), c = document.createElement('canvas'); c.width = Math.round(bmp.width * k); c.height = Math.round(bmp.height * k);
    c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height);
    const keepPng = im.mimeType === 'image/png', out = await new Promise(r => c.toBlob(r, keepPng ? 'image/png' : 'image/jpeg', 0.85));
    repl[im.bufferView] = new Uint8Array(await out.arrayBuffer()); im.mimeType = keepPng ? 'image/png' : 'image/jpeg';
  }
  if (!Object.keys(repl).length) return {blob, changed: false};
  const parts = []; let off = 0;
  json.bufferViews.forEach((bv, i) => {
    const o = bv.byteOffset || 0, data = repl[i] || bin.slice(o, o + bv.byteLength);
    bv.byteOffset = off; bv.byteLength = data.length; parts.push(data); off += data.length;
    const pad = (4 - off % 4) % 4; if (pad) { parts.push(new Uint8Array(pad)); off += pad; }
  });
  json.buffers[0].byteLength = off;
  const js = new TextEncoder().encode(JSON.stringify(json)), jb = new Uint8Array(js.length + (4 - js.length % 4) % 4).fill(0x20); jb.set(js);
  const h = new DataView(new ArrayBuffer(12)), jh = new DataView(new ArrayBuffer(8)), bh = new DataView(new ArrayBuffer(8));
  h.setUint32(0, 0x46546C67, true); h.setUint32(4, 2, true); h.setUint32(8, 12 + 8 + jb.length + 8 + off, true);
  jh.setUint32(0, jb.length, true); jh.setUint32(4, 0x4E4F534A, true); bh.setUint32(0, off, true); bh.setUint32(4, 0x004E4942, true);
  return {blob: new Blob([h, jh, jb, bh, ...parts], {type: 'model/gltf-binary'}), changed: true};
}
