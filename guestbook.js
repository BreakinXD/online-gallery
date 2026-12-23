// The guestbook of a published gallery: everyone who can visit reads it, people who are logged in write in it.
// Used by gallery.html, lite.html and my.html. Written in old-style JavaScript, because lite.html runs on very old browsers.
// Names and messages come from strangers, so they are only ever added as plain text.
var GUESTBOOK = (function () {
  'use strict';
  var css = '.gb h2{margin:0 48px 4px 0;font:400 28px/1.2 "Iowan Old Style",Palatino,Georgia,serif}' +
    '.gb p{margin:0 0 12px;font-size:16px;line-height:1.5}.gb a{color:inherit;text-decoration:underline}' +
    '.gb form{margin:16px 0 0}.gb label{display:block;margin:0 0 12px;font-size:14px;color:inherit}' +
    '.gb input,.gb textarea{display:block;-webkit-box-sizing:border-box;box-sizing:border-box;width:100%;margin-top:4px;padding:9px 10px;border:1px solid #8b8b88;border-radius:4px;background:#fff;color:#1d1d1f;font:inherit;font-size:16px}' +
    '.gb textarea{min-height:96px;resize:vertical}' +
    '.gb button{padding:9px 16px;border:1px solid;border-radius:4px;background:none;color:inherit;font:inherit;font-size:15px;cursor:pointer}' +
    '.gb button:disabled{opacity:.5}.gb button:focus,.gb input:focus,.gb textarea:focus{outline:3px solid #6aa7ff;outline-offset:1px}' +
    '.gb .gbe{margin-top:24px;overflow-wrap:anywhere;word-wrap:break-word}.gb .gbe b,.gb .gbe span{unicode-bidi:isolate}' +
    '.gb .gbe p{margin:4px 0;white-space:pre-line}.gb .gbd{font-size:14px;opacity:.8}' +
    '.gb .gbe button{padding:8px 0;border:0;font-size:14px;text-decoration:underline}';
  function add(parent, tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.appendChild(document.createTextNode(text));
    parent.appendChild(e); return e;
  }
  function stored(set) { try { if (set !== undefined) localStorage.setItem('gallery-guestbook-name', set); return localStorage.getItem('gallery-guestbook-name') || ''; } catch (e) { return ''; } }
  function day(t) { var d = new Date(t); try { return d.toLocaleDateString([], {dateStyle: 'long'}); } catch (e) { return d.toLocaleDateString(); } }

  // o.page: where to come back to after logging in. o.ready(): the guestbook can be shown. o.counted(n). o.missing(): the database does not have guestbooks yet
  function open(box, id, o) {
    var last = '', count = 0;
    if (!document.getElementById('gbCss')) { var st = document.createElement('style'); st.id = 'gbCss'; st.appendChild(document.createTextNode(css)); document.getElementsByTagName('head')[0].appendChild(st); }
    box.innerHTML = '';
    var all = add(box, 'div', 'gb'); add(all, 'h2', '', 'Guestbook');
    var write = add(all, 'div'), note = add(all, 'p'), list = add(all, 'div'), more = add(all, 'button', '', 'Show older messages');
    if (CLOUD.show) { var rep = add(add(all, 'p', 'gbd'), 'a', '', 'Report this gallery or a work in it'); rep.href = 'report.html?show=' + encodeURIComponent(CLOUD.show); rep.target = '_blank'; rep.parentNode.style.marginTop = '28px'; }
    note.setAttribute('role', 'status'); more.type = 'button'; more.style.display = 'none'; more.style.marginTop = '24px';
    function say(t) { note.innerHTML = ''; note.appendChild(document.createTextNode(t)); note.style.display = t ? '' : 'none'; }
    function counted(n) { count = n; if (o.counted) o.counted(n); }
    function empty() { if (!count) say('Nobody has written here yet.'); }

    function form(canWrite) {
      write.innerHTML = '';
      if (!canWrite) {
        if (CLOUD.loggedIn()) return add(write, 'p', '', 'New messages can be written while the gallery is open.');
        var p = add(write, 'p'), a = add(p, 'a', '', 'Log in'); a.href = 'my.html';
        a.onclick = function () { try { localStorage.setItem('gallery-next', o.page); } catch (e) {} };
        p.appendChild(document.createTextNode(' to write a message.')); return;
      }
      var f = add(write, 'form'), l = add(f, 'label', '', 'Name'), name = add(l, 'input'), l2 = add(f, 'label', '', 'Message'), text = add(l2, 'textarea'), send = add(f, 'button', '', 'Write in the guestbook');
      name.maxLength = 40; name.required = true; name.setAttribute('autocomplete', 'off'); name.value = stored(); text.maxLength = 1000; text.required = true;
      add(f, 'p', 'gbd', 'Everyone who visits this gallery can read your name and message.').style.marginTop = '8px';
      f.onsubmit = function (e) {
        e.preventDefault();
        if (!name.value.replace(/\s/g, '') || !text.value.replace(/\s/g, '')) return say('Fill in a name and a message.');
        send.disabled = true; say('Sending...');
        CLOUD.addComment(id, name.value, text.value, function (err, d) {
          send.disabled = false;
          if (err) return say(d && d.code === 'P0001' ? d.message : 'Your message could not be sent. Check your connection and try again.');
          stored(name.value); text.value = ''; load(true);
        });
      };
    }
    function entry(c) {
      var e = add(list, 'div', 'gbe'); add(e, 'b', '', c.name).dir = 'auto';
      add(e, 'div', 'gbd', day(c.created_at) + (c.host ? ', made this gallery' : '') + (c.hidden ? '. Hidden from other visitors, because it was written while the gallery was private' : '') + (c.taken_down ? '. Hidden from visitors by the owner of this website' : ''));
      add(e, 'p', '', c.body).dir = 'auto';
      if (CLOUD.show && !c.mine) {
        var r = add(add(e, 'div', 'gbd'), 'a', '', 'Report'); r.setAttribute('aria-label', 'Report the message from ' + c.name); r.target = '_blank';
        r.href = 'report.html?show=' + encodeURIComponent(CLOUD.show) + '&comment=' + c.id;
      }
      if (!c.can_remove) return;
      var b = add(e, 'button', '', 'Remove'); b.type = 'button'; b.setAttribute('aria-label', 'Remove the message from ' + c.name);
      var sure = false;
      b.onclick = function () {                   // asks on the button itself, because a dialog would interrupt the 3D gallery
        if (!sure) { sure = true; b.innerHTML = 'Remove for good?'; b.removeAttribute('aria-label'); return; }
        b.disabled = true;
        CLOUD.removeComment(c.id, function (err, gone) {
          if (err || !gone) { b.disabled = false; return say('The message could not be removed. Reload the page and try again.'); }
          list.removeChild(e); counted(count - 1); say('The message is removed.'); if (!count) empty();
        });
      };
    }
    function load(fresh) {
      more.disabled = true;
      CLOUD.comments(id, fresh ? '' : last, function (err, d) {
        more.disabled = false;
        if (err && d && /^PGRST20/.test(d.code)) { if (o.missing) o.missing(); return; }
        if (o.ready) o.ready();
        if (err || !d) { say('The guestbook could not be loaded. Check your connection.'); more.innerHTML = 'Try again'; more.style.display = ''; more.onclick = function () { load(fresh); }; return; }
        if (fresh) { list.innerHTML = ''; if (!write.getElementsByTagName('form').length) form(d.can_write); }
        say(''); more.innerHTML = 'Show older messages'; more.onclick = function () { load(false); };
        for (var i = 0; i < d.list.length; i++) { entry(d.list[i]); last = d.list[i].created_at; }
        counted(d.count); empty(); more.style.display = d.more ? '' : 'none';
      });
    }
    say('Loading...'); load(true);
  }
  return {open: open};
})();
