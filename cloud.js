// Opens a published exhibition (index.html?show=its-link) and keeps drafts of different exhibitions apart.
// Used by index.html, lite.html and editor.html. Written in old-style JavaScript, because lite.html runs on very old browsers.
var CLOUD = (function () {
  'use strict';
  function param(n) {
    var m = new RegExp('[?&]' + n + '=([^&]*)').exec(location.search);
    try { return m ? decodeURIComponent(m[1]) : ''; } catch (e) { return ''; }
  }
  var base = (window.SUPABASE_URL || '').replace(/\/+$/, ''), key = window.SUPABASE_KEY || '', id = param('id'), DAY = 86400;
  if (!/^[0-9a-f-]{36}$/.test(id)) id = '';
  var suffix = id ? ':' + id : '';

  function post(path, body, done) {
    var x = new XMLHttpRequest();
    x.onreadystatechange = function () {
      if (x.readyState !== 4) return;
      var j = null, ok = x.status >= 200 && x.status < 300;
      try { j = JSON.parse(x.responseText); } catch (e) { ok = false; }
      done(ok ? null : new Error('Server answered ' + x.status), j);
    };
    x.open('POST', base + path, true);
    x.setRequestHeader('Content-Type', 'application/json'); x.setRequestHeader('apikey', key); x.setRequestHeader('Authorization', 'Bearer ' + key);
    x.send(JSON.stringify(body));
  }
  // The files are private, so each one needs a temporary address. Addresses are kept for a while, so the browser can reuse files it already has.
  function addresses(show, done) {
    var store = 'gallery-show:' + show.id, now = new Date().getTime(), old = {}, map = {}, ask = [], paths = {}, p;
    try { old = JSON.parse(localStorage.getItem(store)) || {}; } catch (e) {}
    if (!(old.until > now + DAY * 1000 / 4)) old = {until: now + DAY * 1000, urls: {}};
    for (p in show.files) if (Object.prototype.hasOwnProperty.call(show.files, p)) {
      var name = show.id + '/' + show.files[p];
      if (old.urls[name]) map[p] = old.urls[name]; else { if (!paths[name]) { paths[name] = []; ask.push(name); } paths[name].push(p); }
    }
    if (!ask.length) return done(null, map);
    post('/storage/v1/object/sign/exhibitions', {expiresIn: Math.floor((old.until - now) / 1000), paths: ask}, function (err, list) {
      if (err) return done(err);
      for (var i = 0; i < list.length; i++) if (list[i].signedURL && paths[list[i].path]) {
        var u = base + '/storage/v1' + list[i].signedURL; old.urls[list[i].path] = u;
        for (var k = 0; k < paths[list[i].path].length; k++) map[paths[list[i].path][k]] = u;
      }
      try { localStorage.setItem(store, JSON.stringify(old)); } catch (e) {}
      done(null, map);
    });
  }
  function when(t) { var d = new Date(t); try { return d.toLocaleString([], {dateStyle: 'long', timeStyle: 'short'}); } catch (e) { return d.toLocaleString(); } }
  return {
    on: !!(base && key), url: base, key: key, show: param('show'), id: id, DAY: DAY, when: when,
    draftKey: 'gallery-draft' + suffix, dbName: 'gallery-editor' + suffix, filesKey: 'gallery-files' + suffix,
    // done(message, data, files): message is a text for the visitor when there is nothing to walk through
    load: function (slug, done) {
      var failed = 'The exhibition could not be loaded. Check your connection and reload the page.';
      if (!base || !key) return done('Online exhibitions are not set up on this site yet.');
      post('/rest/v1/rpc/get_exhibition', {p_slug: slug}, function (err, s) {
        if (err) return done(failed);
        if (!s) return done('There is no exhibition at this address. Check the link, or ask the person who sent it.');
        if (s.status === 'soon') return done('"' + s.title + '" opens on ' + when(s.opens_at) + '.');
        if (s.status !== 'open') return done('"' + s.title + '" closed on ' + when(s.closes_at) + '.');
        addresses(s, function (e2, map) {
          if (e2) return done(failed);
          if (s.data.exhibition) delete s.data.exhibition.trackers;      // a stranger's exhibition must not choose which servers visitors connect to
          done(null, s.data, map);
        });
      });
    }
  };
})();
