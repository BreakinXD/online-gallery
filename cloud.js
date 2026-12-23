// Lists the published galleries, opens one of them (gallery.html?show=its-link) and keeps drafts of different exhibitions apart.
// Used by all pages. Written in old-style JavaScript, because index.html and lite.html run on very old browsers.
var CLOUD = (function () {
  'use strict';
  function param(n) {
    var m = new RegExp('[?&]' + n + '=([^&]*)').exec(location.search);
    try { return m ? decodeURIComponent(m[1]) : ''; } catch (e) { return ''; }
  }
  var base = (window.SUPABASE_URL || '').replace(/\/+$/, ''), key = window.SUPABASE_KEY || '', id = param('id'), DAY = 86400;
  if (!/^[0-9a-f-]{36}$/.test(id)) id = '';
  var suffix = id ? ':' + id : '';

  // The account that is logged in on this browser. Pages for visitors only load the big account library when the login has to be renewed.
  function session() {
    try { return JSON.parse(localStorage.getItem('sb-' + base.replace(/^https?:\/\//, '').split(/[.:]/)[0] + '-auth-token')); } catch (e) { return null; }
  }
  function token(done) {                          // done(''): nobody is logged in
    var s = session();
    if (!s || !s.access_token) return done('');
    if (s.expires_at > new Date().getTime() / 1000 + 60) return done(s.access_token);
    function renew() {
      try {
        window.supabase.createClient(base, key, {auth: {autoRefreshToken: false, detectSessionInUrl: false}}).auth.getSession().then(function (r) {
          done(r.data.session ? r.data.session.access_token : '');
        }, function () { done(''); });
      } catch (e) { done(''); }
    }
    if (window.supabase) return renew();
    var x = document.createElement('script'); x.src = 'supabase.js'; x.onload = renew; x.onerror = function () { done(''); };
    document.body.appendChild(x);
  }
  function post(path, body, who, done) {          // who: a token, or '' for any visitor
    var x = new XMLHttpRequest();
    x.onreadystatechange = function () {
      if (x.readyState !== 4) return;
      var j = null, ok = x.status >= 200 && x.status < 300;
      try { j = JSON.parse(x.responseText); } catch (e) { ok = false; }
      done(ok ? null : new Error('Server answered ' + x.status), j);
    };
    x.open('POST', base + path, true);
    x.setRequestHeader('Content-Type', 'application/json'); x.setRequestHeader('apikey', key); x.setRequestHeader('Authorization', 'Bearer ' + (who || key));
    x.send(JSON.stringify(body));
  }
  // The files are private, so each one needs a temporary address. Addresses are kept for a while, so the browser can reuse files it already has.
  function sign(bucket, store, names, who, done) {        // done(error, {name: address})
    var now = new Date().getTime(), old = {}, map = {}, ask = [], i;
    try { old = JSON.parse(localStorage.getItem(store)) || {}; } catch (e) {}
    if (!(old.until > now + DAY * 1000 / 4)) old = {until: now + DAY * 1000, urls: {}};
    for (i = 0; i < names.length; i++) { if (old.urls[names[i]]) map[names[i]] = old.urls[names[i]]; else ask.push(names[i]); }
    if (!ask.length) return done(null, map);
    post('/storage/v1/object/sign/' + bucket, {expiresIn: Math.floor((old.until - now) / 1000), paths: ask}, who, function (err, list) {
      if (err) return done(err);
      for (i = 0; i < list.length; i++) if (list[i].signedURL) map[list[i].path] = old.urls[list[i].path] = base + '/storage/v1' + list[i].signedURL;
      try { localStorage.setItem(store, JSON.stringify(old)); } catch (e) {}
      done(null, map);
    });
  }
  function addresses(show, who, done) {           // done(error, {file path in the exhibition: address})
    var names = [], seen = {}, own = Object.prototype.hasOwnProperty, p, n;
    for (p in show.files) if (own.call(show.files, p)) { n = show.id + '/' + show.files[p]; if (!seen[n]) { seen[n] = true; names.push(n); } }
    sign('exhibitions', 'gallery-show:' + show.id, names, who, function (err, byName) {
      if (err) return done(err);
      var map = {};
      for (p in show.files) if (own.call(show.files, p) && byName[show.id + '/' + show.files[p]]) map[p] = byName[show.id + '/' + show.files[p]];
      done(null, map);
    });
  }
  function when(t) { var d = new Date(t); try { return d.toLocaleString([], {dateStyle: 'long', timeStyle: 'short'}); } catch (e) { return d.toLocaleString(); } }
  return {
    on: !!(base && key), url: base, key: key, show: param('show'), id: id, DAY: DAY, when: when,
    draftKey: 'gallery-draft' + suffix, dbName: 'gallery-editor' + suffix, filesKey: 'gallery-files' + suffix,
    loggedIn: function () { var s = session(); return !!(s && s.access_token); },
    // The home screen. done(error, {main, list, more})
    galleries: function (offset, done) { post('/rest/v1/rpc/list_galleries', {p_offset: offset}, '', done); },
    // The private galleries this account is invited to, and its own. done(error, list)
    privateGalleries: function (done) { token(function (t) { if (!t) return done(new Error('Not logged in')); post('/rest/v1/rpc/list_private_galleries', {}, t, done); }); },
    // The weekly competition, in one line for the home screen. done(error, {running, enter_until, vote_until, works, has_results})
    competition: function (done) { post('/rest/v1/rpc/competition_now', {}, '', done); },
    // The winners that hang in the main gallery, if show is its link name ('' for this website's own exhibition). done(error, {main, works}, {name of the picture: address})
    winners: function (show, done) {
      post('/rest/v1/rpc/competition_winners', {}, '', function (err, w) {
        var names = [], i;
        for (i = 0; !err && i < w.works.length; i++) names.push(w.works[i].file);
        if (err || !names.length || (w.main || '') !== show) return done(err, w, {});
        sign('works', 'gallery-winners', names, '', function (e2, map) { done(e2, w, map); });
      });
    },
    // The guestbook. done(error, answer): on an error, answer.message may say why
    comments: function (id, before, done) { token(function (t) { post('/rest/v1/rpc/list_comments', {p_id: id, p_before: before || null}, t, done); }); },
    addComment: function (id, name, text, done) { token(function (t) { post('/rest/v1/rpc/add_comment', {p_id: id, p_name: name, p_body: text}, t, done); }); },
    removeComment: function (id, done) { token(function (t) { post('/rest/v1/rpc/remove_comment', {p_id: id}, t, done); }); },
    // Talks. done(error, answer), like the guestbook. Every function of the database that has to do with talks can be asked this way
    ask: function (name, body, done) { token(function (t) { post('/rest/v1/rpc/' + name, body, t, done); }); },
    // Reporting a problem, see report.html. r: the parameters of report_problem in schema.sql. done(error, answer), like the guestbook
    report: function (r, done) { token(function (t) { post('/rest/v1/rpc/report_problem', r, t, done); }); },
    // One work in the voting, or a winner, by the name of its picture. done(error, work or null, address of the picture)
    competitionWork: function (file, done) {
      post('/rest/v1/rpc/competition_state', {}, '', function (err, s) {
        var all = [], i, w = null;
        if (err || !s) return done(err || new Error('No answer'));
        if (s.voting) all = all.concat(s.voting.works);
        for (i = 0; i < s.results.length; i++) all = all.concat(s.results[i].works);
        for (i = 0; i < all.length; i++) if (all[i].file === file) w = all[i];
        if (!w) return done(null, null);
        sign('works', 'gallery-winners', [file], '', function (e2, map) { done(null, w, e2 ? '' : map[file]); });
      });
    },
    // done({id of the gallery: address of its picture})
    covers: function (cards, done) {
      var names = [], i, secret = false;
      for (i = 0; i < cards.length; i++) if (cards[i].cover) { names.push(cards[i].id + '/' + cards[i].cover); secret = secret || cards[i].secret; }
      function go(t) { sign('exhibitions', 'gallery-covers', names, t, function (err, map) {
        var out = {};
        for (i = 0; !err && i < cards.length; i++) out[cards[i].id] = map[cards[i].id + '/' + cards[i].cover];
        done(out);
      }); }
      if (secret) token(go); else go('');
    },
    // done(message, data, files, login): message is a text for the visitor when there is nothing to walk through. login: logging in may help
    load: function (slug, done) {
      var failed = 'The exhibition could not be loaded. Check your connection and reload the page.';
      if (!base || !key) return done('Online exhibitions are not set up on this site yet.');
      var review = param('review') === '1';       // the gallery owner looks at something that was reported, see reports.html
      function ask(who) { post('/rest/v1/rpc/get_exhibition', review ? {p_slug: slug, p_review: true} : {p_slug: slug}, who, function (err, s) {
        if (err) return done(failed);
        if (s && s.status === 'private') {
          if (who) return done('This gallery is private, and the account you are logged in with is not invited. Ask the person who sent the link to invite your email address.');
          return token(function (t) { if (t) ask(t); else done('This gallery is private. Log in with the email address that was invited.', null, null, true); });
        }
        if (!s) return done('There is no exhibition at this address. Check the link, or ask the person who sent it.');
        if (s.status === 'hidden') return done('This gallery is not available at the moment, because Online Gallery has taken it down.');
        if (s.status === 'soon') return done('"' + s.title + '" opens on ' + when(s.opens_at) + '.');
        if (s.status !== 'open') return done('"' + s.title + '" closed on ' + when(s.closes_at) + '.');
        CLOUD.showing = s.id;                     // for the guestbook
        CLOUD.secret = !!who && !review;                     // only for invited accounts
        CLOUD.room = 'show-' + s.id;              // where visitors of this exhibition meet. The id of a private one is only known to its guests
        addresses(s, who, function (e2, map) {
          if (e2) return done(failed);
          if (s.data.exhibition) delete s.data.exhibition.trackers;      // a stranger's exhibition must not choose which servers visitors connect to
          done(null, s.data, map);
        });
      }); }
      if (review) token(ask); else ask('');
    }
  };
})();
