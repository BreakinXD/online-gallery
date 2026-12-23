// Hangs the winners of the weekly competition in the main gallery: adds one room to the exhibition, with a doorway in an outer wall that has space for it.
// Used by gallery.html and lite.html, and written in old-style JavaScript because lite.html runs on very old browsers.
var WINNERS = (function () {
  'use strict';
  var OPPOSITE = {back: 'front', front: 'back', left: 'right', right: 'left'}, SLOT = 4;      // metres of wall per work, the widest work is 3.4
  function side(r, wall) { return wall === 'back' || wall === 'front' ? r.w : r.d; }

  // A square room of the given size behind a wall of r, with the doorway at position "at" of that wall
  function behind(r, wall, at, size) {
    var n = {w: size, d: size};
    if (wall === 'back' || wall === 'front') { n.x = r.x + at; n.z = r.z + (wall === 'back' ? -1 : 1) * (r.d + size) / 2; }
    else { n.z = r.z + at; n.x = r.x + (wall === 'left' ? -1 : 1) * (r.w + size) / 2; }
    return n;
  }
  function overlaps(a, b) { return Math.abs(a.x - b.x) < (a.w + b.w) / 2 - 0.01 && Math.abs(a.z - b.z) < (a.d + b.d) / 2 - 0.01; }
  // How far the middle of the doorway is from the nearest thing on the wall or in front of it
  function clearance(d, r, wall, at) {
    var best = 99, i, a, s = side(r, wall), across = wall === 'back' || wall === 'front', t = r.text, depth = (across ? r.d : r.w) / 2, sign = wall === 'back' || wall === 'left' ? -1 : 1;
    function thing(x, z) {                        // something on the floor, as metres from the room centre
      var along = across ? x : z, off = Math.abs(sign * depth - (across ? z : x));
      if (off < 2.5) best = Math.min(best, Math.abs(along - at) + 1);
    }
    for (i = 0; i < (r.doors || []).length; i++) if (r.doors[i].wall === wall) best = Math.min(best, Math.abs(r.doors[i].at - at));
    if (t && (t.wall || 'back') === wall) best = Math.min(best, Math.abs((t.at === undefined ? -(s / 2 - 1.4) : t.at) - at) + 0.8);
    for (i = 0; i < (d.art || []).length; i++) {
      a = d.art[i];
      if ((a.room || 'hall') !== r.id) continue;
      if (a.type === 'sculpture') thing(a.x || 0, a.z || 0); else if (a.wall === wall) best = Math.min(best, Math.abs(a.at - at));
    }
    for (i = 0; i < (r.speakers || []).length; i++) thing(r.speakers[i].x || 0, r.speakers[i].z || 0);
    return best;
  }
  function place(d, size) {
    var walls = ['back', 'right', 'left', 'front'], best = null, i, j, k, m, r, at, room, free, score;
    for (i = 0; i < d.rooms.length; i++) for (j = 0; j < 4; j++) {
      r = d.rooms[i]; if (r.model) continue;      // a room made in Blender has its own walls
      for (m = 0; m <= side(r, walls[j]) / 2 - 1.5; m += 0.5) for (k = -1; k <= 1; k += 2) {
        at = m * k; room = behind(r, walls[j], at, size);
        for (free = true, score = 0; free && score < d.rooms.length; score++) free = !overlaps(room, d.rooms[score]);
        if (!free) continue;
        score = Math.min(clearance(d, r, walls[j], at), 3);       // 3 metres is enough, then the first room in the list wins
        if (!best || score > best.score) best = {score: score, r: r, wall: walls[j], at: at, room: room};
        if (score === 3) return best;
      }
    }
    return best;
  }
  function label(w) {
    var places = ['First', 'Second', 'Third'], text = (places[w.place - 1] || 'Number ' + w.place) + (w.place <= 3 ? ' place' : '') + ' in round ' + w.round + ' of the weekly competition.';
    return (w.about ? w.about + ' ' : '') + text;
  }
  function hang(d, works) {
    var per = Math.max(3, Math.ceil(works.length / 3)), size = per * SLOT + 1.5, spot = place(d, size), room, i, w, wall, n, order, dir;
    if (!spot) return;
    room = spot.room; room.id = 'weekly-winners'; room.name = 'Weekly winners'; room.h = 4.2; room.color = '#e9eaec'; room.speakers = [];
    room.doors = [{wall: OPPOSITE[spot.wall], at: 0}];
    room.text = {title: 'Weekly winners', body: 'Visitors and a jury choose these works every week. The newest winners hang on the wall across from the doorway.', wall: OPPOSITE[spot.wall], at: 3.4};
    spot.r.doors = (spot.r.doors || []).concat([{wall: spot.wall, at: spot.at}]);
    d.rooms.push(room); d.art = d.art || [];
    // First the wall across from the doorway, then the two beside it, always from left to right for someone who looks at the wall
    order = [spot.wall].concat(spot.wall === 'back' || spot.wall === 'front' ? ['left', 'right'] : ['back', 'front']);
    for (i = 0; i < works.length; i++) {
      w = works[i]; wall = order[Math.floor(i / per)]; dir = wall === 'back' || wall === 'right' ? 1 : -1;
      n = Math.min(per, works.length - Math.floor(i / per) * per);
      d.art.push({type: w.type || undefined, title: w.title, artist: w.artist, year: w.year, medium: w.medium, desc: label(w), price: w.price, contact: w.contact, img: 'winners/' + w.file,
        h: Math.max(0.5, Math.min(w.height || 1.5, 2.4)), room: room.id, wall: wall, at: dir * ((i % per) - (n - 1) / 2) * SLOT});
    }
  }
  return {
    // d: the exhibition, show: its link name ('' for this website's own one), files: addresses of its files. Always calls done, also when the winners cannot be loaded.
    add: function (d, show, files, done) {
      var ready = false;
      function go() { if (!ready) { ready = true; done(); } }
      if (!CLOUD.on) return go();
      setTimeout(go, 5000);                       // a slow answer must not keep visitors out
      CLOUD.winners(show, function (err, w, map) {
        if (ready || err || !w) return go();
        var works = [], i;
        for (i = 0; i < w.works.length; i++) if (map[w.works[i].file]) { works.push(w.works[i]); files['winners/' + w.works[i].file] = map[w.works[i].file]; }
        try { if (works.length) hang(d, works); } catch (e) {}
        go();
      });
    }
  };
})();
