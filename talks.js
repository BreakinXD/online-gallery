// Talks: a gallery's maker plans a talk on my.html, the visitors see it announced, and during the talk they hear the speaker live.
// Used by gallery.html (TALKS.visit) and my.html (TALKS.plan), after cloud.js. gallery.html also needs visitors.js.
// The sound goes straight from the speaker's browser to every listener, also to those in other groups of visitors. The database only helps them find each other.
const TALKS = (function () {
  'use strict';
  const MOST = 40;                              // listeners at the same time. Each one costs the speaker about 45 kbit/s of upload and a little processor time
  const SERVERS = [{urls: ['stun:stun.l.google.com:19302', 'stun:stun.cloudflare.com:3478']}];           // they only tell a browser its own internet address
  const make = (tag, props, ...kids) => { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; };
  const ask = (name, body) => new Promise((res, rej) => CLOUD.ask(name, body, (err, d) => {
    if (!err) return res(d);
    const e = new Error(d && d.code === 'P0001' ? d.message : 'The connection to the gallery did not work. Try again.'); e.code = d && d.code; rej(e);
  }));
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const day = t => new Date(t).toDateString(), clock = t => new Date(t).toLocaleTimeString([], {hour: '2-digit', minute: '2-digit'});
  const when = t => day(t) === day(Date.now()) ? 'today at ' + clock(t) : 'on ' + CLOUD.when(t);

  // ---- Connections ----
  function gathered(pc) {                       // the note has to contain all addresses of this browser, but do not wait long for a slow one
    return new Promise(res => {
      const done = () => { if (pc.iceGatheringState === 'complete') res(); };
      pc.addEventListener('icegatheringstatechange', done); setTimeout(res, 2500); done();
    });
  }
  const parse = t => { try { return typeof t === 'string' && t.length < 4000 ? JSON.parse(t) || {} : {}; } catch (e) { return {}; } };
  const tell = (ch, d) => { if (ch && ch.readyState === 'open' && ch.bufferedAmount < 65536) try { ch.send(JSON.stringify(d)); } catch (e) {} };

  // The speaker's side. o: {talk, me(): {i, n, l, x, z, y}, changed(), asked({id, name, text}), over(text)}
  async function speak(o) {
    const run = await ask('start_talk', {p_talk: o.talk.id});
    const AC = new (window.AudioContext || window.webkitAudioContext)(), out = AC.createMediaStreamDestination(), meter = AC.createAnalyser(), all = new Set(), wave = new Uint8Array(512);
    // Every listener gets this track from the beginning. It is silent until the speaker presses the microphone button.
    const track = out.stream.getAudioTracks()[0]; meter.fftSize = 512; meter.connect(out);
    let mic = null, source = null, off = false, last = '', lastAt = 0, turning = false;
    const here = () => Array.from(all).filter(l => l.ready), micOn = () => !!mic;
    const s = {get listeners() { return here().length; }, get mic() { return micOn(); }, get off() { return off; }};
    function micOff() {                         // really lets go of the microphone, so the browser's red sign goes away too
      if (!mic) return; source.disconnect(); mic.getTracks().forEach(t => { t.onended = null; t.stop(); }); mic = source = null; here().forEach(l => tell(l.ch, {t: 'mic', on: false})); o.changed();
    }
    s.setMic = async on => {                    // only ever called by a press on the button. Gives a text when it did not work
      if (off || turning || on === micOn()) return ''; if (!on) { micOff(); return ''; }
      turning = true;
      try {
        AC.resume();
        const m = await navigator.mediaDevices.getUserMedia({audio: {echoCancellation: true, noiseSuppression: true, autoGainControl: true}});
        if (off) { m.getTracks().forEach(t => t.stop()); return ''; }
        mic = m; source = AC.createMediaStreamSource(m); source.connect(meter); m.getAudioTracks()[0].onended = () => { micOff(); o.changed('The microphone was disconnected.'); };
        here().forEach(l => tell(l.ch, {t: 'mic', on: true})); o.changed(); return '';
      } catch (e) {
        return e && e.name === 'NotAllowedError' ? 'Your browser did not allow the microphone. Allow it with the icon next to the address bar, then press the button again.' : 'No microphone was found, or another program is using it.';
      } finally { turning = false; }
    };
    s.level = () => { if (!mic) return 0; meter.getByteTimeDomainData(wave); return Math.min(1, Math.max(...wave.map(v => Math.abs(v - 128))) / 80); };
    s.mute = id => { all.forEach(l => { if (l.id === id) l.muted = true; }); };
    function drop(l) { if (!all.delete(l)) return; clearTimeout(l.late); l.pc.close(); if (!off) o.changed(); }
    async function letIn(k) {
      if (all.size >= MOST) return ask('answer_knock', {p_run: run, p_knock: k.id, p_answer: 'full'});
      const pc = new RTCPeerConnection({iceServers: SERVERS}), l = {id: k.id, pc, ch: null, ready: false, name: 'Guest', asked: 0, muted: false}; all.add(l);
      l.late = setTimeout(() => { if (!l.ready) drop(l); }, 30000);
      pc.onconnectionstatechange = () => { if (/failed|closed/.test(pc.connectionState)) drop(l); else if (pc.connectionState === 'disconnected') setTimeout(() => { if (pc.connectionState === 'disconnected') drop(l); }, 10000); };
      pc.ondatachannel = e => {
        if (l.ch) return e.channel.close(); const ch = l.ch = e.channel;
        ch.onopen = () => { l.ready = true; tell(ch, {t: 'mic', on: micOn()}); last = ''; o.changed(); }; if (ch.readyState === 'open') ch.onopen();
        ch.onclose = () => drop(l);
        ch.onmessage = m => {                   // listeners are strangers: what they send is checked like the chat
          const d = parse(m.data); if (d.t !== 'ask' || l.muted || performance.now() - l.asked < 4000 && l.asked) return;
          const text = VISITORS.cleanText(d.text); if (VISITORS.textProblem(text)) return;
          l.asked = performance.now(); l.name = VISITORS.nameProblem(d.n) ? 'Guest' : VISITORS.tidy(d.n); o.asked({id: l.id, name: l.name, text});
        };
      };
      try {
        await pc.setRemoteDescription({type: 'offer', sdp: k.offer});
        const sender = pc.addTrack(track, out.stream); await pc.setLocalDescription(await pc.createAnswer());
        try { const p = sender.getParameters(); if (p.encodings && p.encodings.length) { p.encodings[0].maxBitrate = 32000; await sender.setParameters(p); } } catch (e) {}      // enough for a clear voice
        await gathered(pc); await ask('answer_knock', {p_run: run, p_knock: k.id, p_answer: pc.localDescription.sdp});
      } catch (e) { drop(l); }
    }
    function close() { off = true; micOff(); all.forEach(l => { tell(l.ch, {t: 'end'}); setTimeout(() => { clearTimeout(l.late); l.pc.close(); }, 500); }); all.clear(); track.stop(); AC.close().catch(() => {}); }
    s.end = async () => { if (off) return; close(); for (let i = 0; i < 3; i++) try { return await ask('end_talk', {p_run: run}); } catch (e) { await wait(1500); } };
    (async () => {                              // the door: who wants to listen?
      let bad = 0; const known = new Set();
      while (!off) {
        try {
          const list = await ask('talk_door', {p_run: run}); bad = 0; if (off) return;
          if (!list) { close(); return o.over('This talk was ended, or taken over by another tab.'); }
          list.forEach(k => { if (!known.has(k.id)) { known.add(k.id); letIn(k).catch(() => {}); } });
        } catch (e) { if (++bad === 3) o.changed('The connection to the gallery is gone. People who are listening still hear you, but nobody new can join until it is back.'); }
        await wait(bad ? 5000 : 2000);
      }
    })();
    (async () => {                              // where the speaker stands, so that every group sees them
      while (!off) {
        const m = o.me(), key = JSON.stringify(m), t = performance.now();
        if (key !== last || t - lastAt > 2000) { last = key; lastAt = t; here().forEach(l => tell(l.ch, Object.assign({t: 'at'}, m))); }
        await wait(200);
      }
    })();
    return s;
  }

  // The listener's side. o: {talk, changed(), over(text)}. Keeps trying for a while when the connection breaks.
  function listen(o) {
    const el = new Audio(); el.autoplay = true;
    let off = false, pc = null, ch = null;
    const s = {state: 'connecting', mic: false, at: null, asked: 0, get off() { return off; }, sound: el};
    const num = v => typeof v === 'number' && isFinite(v) && Math.abs(v) < 1e6;
    function stop(text) { if (off) return; off = true; s.mic = false; s.at = null; if (pc) pc.close(); el.srcObject = null; o.over(text || ''); }
    s.leave = () => stop('');
    s.ask = (name, raw) => {                    // gives '' when the question was sent
      const text = VISITORS.cleanText(raw), bad = VISITORS.textProblem(text); if (bad) return bad;
      if (s.state !== 'on') return 'You are not connected to the speaker at the moment.';
      if (s.asked && performance.now() - s.asked < 5000) return 'Wait a few seconds before your next question.';
      s.asked = performance.now(); tell(ch, {t: 'ask', n: name, text}); return '';
    };
    async function once() {                     // one connection, from beginning to end. Gives true when it worked for a while
      const p = pc = new RTCPeerConnection({iceServers: SERVERS}); let opened = false, close; const closed = new Promise(r => { close = r; });
      p.addTransceiver('audio', {direction: 'recvonly'}); const c = ch = p.createDataChannel('talk');
      p.ontrack = e => { el.srcObject = e.streams[0] || new MediaStream([e.track]); el.play().catch(() => {}); };
      p.onconnectionstatechange = () => { if (/failed|closed/.test(p.connectionState)) close(); else if (p.connectionState === 'disconnected') setTimeout(() => { if (p.connectionState === 'disconnected') close(); }, 10000); };
      c.onopen = () => { opened = true; s.state = 'on'; o.changed(); }; c.onclose = close;
      c.onmessage = m => {
        const d = parse(m.data);
        if (d.t === 'mic') { s.mic = d.on === true; o.changed(); }
        else if (d.t === 'end') stop('The talk is over. Thank you for listening.');
        else if (d.t === 'at' && [d.x, d.z, d.y].every(num)) s.at = {id: /^[a-z0-9]{1,12}$/.test(d.i) ? d.i : '', look: VISITORS.safeLook(d.l), x: d.x, z: d.z, y: d.y};
      };
      try {
        await p.setLocalDescription(await p.createOffer()); await gathered(p); if (off) return false;
        const sdp = p.localDescription.sdp.replace(/(a=fmtp:\d+ minptime=[^\r\n]*)/, '$1;usedtx=1');                            // asks the speaker's browser to send almost nothing during silence
        const id = await ask('knock', {p_talk: o.talk.id, p_offer: sdp}); let answer = null;
        for (let i = 0; i < 16 && !answer && !off; i++) { await wait(i < 6 ? 1000 : 2000); answer = await ask('knock_answer', {p_knock: id}); }
        if (off) return false;
        if (answer === 'full') { stop('All ' + MOST + ' places at this talk are taken. Try again in a few minutes.'); return false; }
        if (!answer) return false;
        await p.setRemoteDescription({type: 'answer', sdp: answer}); const late = setTimeout(() => { if (!opened) close(); }, 15000);
        await closed; clearTimeout(late); return opened;
      } finally { p.close(); }
    }
    (async () => {
      let tries = 0, why = '';
      while (!off && tries < 4) {
        s.state = 'connecting'; s.mic = false; s.at = null; o.changed();
        try { tries = await once() ? 0 : tries + 1; why = ''; } catch (e) { tries++; why = e.code === 'P0001' ? e.message : ''; if (/not on right now/.test(why)) return stop('The talk is over.'); }
        if (!off) await wait(1500 + 2000 * tries);
      }
      stop(why || 'The speaker could not be reached. Some offices, schools and mobile networks block this kind of connection.');
    })();
    return s;
  }

  // ---- In the gallery ----
  const CSS = '#talk{position:fixed;left:50%;top:16px;transform:translateX(-50%);z-index:3;width:min(500px,calc(100% - 600px));max-height:calc(100% - 32px);overflow:auto;padding:12px 16px;background:#f8f8f6;color:#1d1d1f;font:15px/1.4 system-ui,sans-serif;box-shadow:0 6px 24px rgba(0,0,0,.3)}' +
    '#talk p{margin:0 0 8px;overflow-wrap:anywhere}#talk .q{color:#5b5b60;font-size:13px}#talk .bad{color:#a3271c}#talk .bs{display:flex;flex-wrap:wrap;gap:8px}#talk .pb.on{background:#1d1d1f;color:#fff}#talk .pb.live{background:#a3271c;border-color:#a3271c;color:#fff}' +
    '#talk .pb:focus-visible,#talk input:focus-visible{outline:3px solid #6aa7ff;outline-offset:2px}#talk form{display:flex;gap:8px;margin:10px 0 0}#talk input{flex:1;min-width:0;padding:7px 10px;border:1px solid #8b8b86;background:#fff;color:#1d1d1f;font:16px system-ui,sans-serif}' +
    '#talk .lv{height:6px;margin:0 0 10px;background:#dcdcd7}#talk .lv i{display:block;height:100%;width:0;background:#2e7d46}#talk ul{list-style:none;margin:10px 0 0;padding:0;max-height:180px;overflow:auto}#talk li{display:flex;gap:8px;align-items:baseline;justify-content:space-between;padding:6px 0;border-top:1px solid #e2e2de;overflow-wrap:anywhere}#talk li span{min-width:0}' +
    '#talk li button{flex:none;border:0;background:none;color:#5b5b60;font:13px system-ui,sans-serif;text-decoration:underline;cursor:pointer}@media (max-width:1000px),(pointer:coarse){#talk{left:auto;right:16px;top:auto;bottom:16px;transform:none;width:min(420px,calc(100% - 108px));max-height:55%}#talk:not([hidden])~#toast{bottom:auto;top:50%}}' +
    '#talksList{margin:0 0 18px;padding:12px 14px;background:#2a4d7c;font-size:15px}#talksList b{display:block}#talksList p{font-size:14px;margin:4px 0 0}#talksList div+div{margin-top:12px}#talksList a{color:#cfe2ff}';
  // o: {id, page, me(), name(), inside(): the visitor has entered, toast(text), quiet(how loud the music may be, 0 to 1), go(x, z), figure({id, label, look, x, z, y} or null), free(): lets go of the mouse}
  function visit(o) {
    document.head.append(make('style', {textContent: CSS}));
    const box = document.getElementById('talk'); let talks = [], ahead = 0, voice = null, stage = null, closed = '', bad = '', asking = false, sure = false, busy = false, questions = [], timer = 0, current = null, drawn = '';
    const now = () => Date.now() + ahead, starts = t => new Date(t.starts_at).getTime(), soon = t => starts(t) - now() < 30 * 60000;
    const btn = (textContent, className, onclick) => make('button', {type: 'button', textContent, className: 'pb ' + (className || ''), onclick});
    const report = t => make('a', {href: 'report.html?show=' + encodeURIComponent(CLOUD.show) + '&talk=' + t.id, target: '_blank', textContent: 'Report this talk'});
    // What the bar is about: my own talk first, then a talk that is on, then one that starts within the hour
    const pick = () => talks.find(t => t.may_speak && soon(t) && !t.live) || talks.find(t => t.live) || talks.find(t => starts(t) - now() < 3600000);
    const music = () => o.quiet(stage && stage.mic ? 0 : voice && voice.mic ? 0.12 : 1);
    function changed(text) { if (typeof text === 'string') o.toast(text); music(); draw(); }
    function over(text) { voice = null; asking = false; o.figure(null); music(); if (text) o.toast(text); draw(true); setTimeout(look, 1500); }
    function join(t) {
      if (voice || stage || !o.inside()) return; current = t; closed = ''; bad = '';
      voice = listen({talk: t, changed, over}); draw(true);
    }
    async function start(t) {
      if (busy || stage) return; busy = true; bad = ''; draw(true);
      if (voice) voice.leave();
      try {
        current = t; questions = [];
        stage = await speak({talk: t, me: o.me, changed, asked: q => { questions.push(q); if (questions.length > 30) questions.shift(); draw(true); },
          over: text => { stage = null; o.toast(text); music(); draw(true); look(); }});
      } catch (e) { bad = e.message; }
      busy = false; draw(true);
    }
    async function finish() {
      if (!sure) { sure = true; draw(true); return; }
      const s = stage; stage = null; sure = false; closed = current.id; music(); draw(true); o.toast('The talk is over.'); await s.end(); look();
    }
    async function mic() { bad = await stage.setMic(!stage.mic); draw(true); }
    function draw(all) {
      const t = stage || voice ? current : pick(), inside = o.inside(); box.hidden = !inside || !t || !stage && !voice && closed === t.id + t.live;
      if (box.hidden) { drawn = ''; return; }
      const key = [t.id, t.live, stage && [stage.listeners, stage.mic], voice && [voice.state, voice.mic], soon(t), busy].join(); if (!all && key === drawn) return; drawn = key;
      const typed = box.querySelector('input'), text = typed ? typed.value : '', had = document.activeElement && box.contains(document.activeElement) ? document.activeElement.dataset.k || 'x' : '';
      const p = (s, c) => make('p', {textContent: s, className: c || ''}), name = '"' + t.title + '"', bs = make('div', {className: 'bs'}), rows = [], add = (k, b) => { b.dataset.k = k; bs.append(b); };
      if (stage) {
        const n = stage.listeners;
        rows.push(p(name + ' is on. ' + (n === 1 ? '1 person is' : n + ' people are') + ' listening' + (n >= MOST ? ', which is the most that fits.' : '.')), p(stage.mic ? 'Your microphone is on. Everyone who is listening hears you.' : 'Your microphone is off. Nobody hears you.', 'q'), make('div', {className: 'lv', hidden: !stage.mic}, make('i')));
        add('mic', btn(stage.mic ? 'Turn the microphone off' : 'Turn the microphone on', stage.mic ? 'live' : 'on', mic)); add('end', btn(sure ? 'End it for everyone?' : 'End the talk', '', finish));
        if (sure) add('no', btn('Go on', '', () => { sure = false; draw(true); }));
      } else if (voice) {
        rows.push(p(voice.state !== 'on' ? 'Connecting you to ' + t.speaker + '...' : voice.mic ? 'You are listening to ' + t.speaker + '.' : 'You are connected. ' + t.speaker + ' has the microphone off at the moment.'));
        if (voice.state === 'on') { add('go', btn('Go to the speaker', '', () => { if (voice && voice.at) o.go(voice.at.x, voice.at.z); })); add('ask', btn('Ask a question', '', () => { asking = !asking; bad = ''; draw(true); const i = box.querySelector('input'); if (i) i.focus(); })); }
        add('leave', btn('Stop listening', '', () => voice.leave())); if (!t.may_speak) { const a = report(t); a.className = 'q'; bs.append(a); }
      } else if (t.may_speak && soon(t)) {
        rows.push(p('Your talk ' + name + (t.live ? ' is on in another tab, or was interrupted.' : starts(t) > now() ? ' starts at ' + clock(t.starts_at) + '.' : ' can start.')), p('Visitors can join when you start. Your microphone stays off until you turn it on.', 'q'));
        const b = btn(busy ? 'Starting...' : t.live ? 'Continue here' : 'Start the talk', 'on', () => start(t)); b.disabled = busy; add('start', b);
        if (t.live) add('listen', btn('Only listen', '', () => join(t)));
      } else if (t.live) { rows.push(p(t.speaker + ' is giving a talk: ' + name)); add('listen', btn('Listen (L)', 'on', () => join(t))); }
      else rows.push(p((starts(t) > now() ? 'Talk at ' + clock(t.starts_at) + ': ' : 'Starting soon: ') + name + ', with ' + t.speaker + '. You can listen here when it starts.'));
      if (!stage && !voice) add('close', btn('Close', '', () => { closed = t.id + t.live; bad = ''; draw(true); }));
      if (bad) rows.push(make('p', {className: 'bad', role: 'alert', textContent: bad}));
      rows.push(bs);
      if (voice && asking) {
        const input = make('input', {maxLength: 200, value: text, placeholder: 'Your question for ' + t.speaker, autocomplete: 'off'}); input.setAttribute('aria-label', 'Your question'); input.dataset.k = 'q';
        const f = make('form', {}, input, btn('Send')); f.lastChild.type = 'submit';
        f.onsubmit = e => { e.preventDefault(); bad = voice ? voice.ask(o.name(), input.value) : ''; if (!bad) { asking = false; o.toast('Your question was sent. Only the speaker can read it.'); } draw(true); };
        rows.push(f);
      }
      if (stage && questions.length) rows.push(make('ul', {}, ...questions.map(q => {
        const b = make('button', {type: 'button', textContent: 'Block', title: 'No more questions from this person', onclick: () => { if (stage) stage.mute(q.id); questions = questions.filter(x => x.id !== q.id); draw(true); }}), d = make('button', {type: 'button', textContent: 'Done', onclick: () => { questions = questions.filter(x => x !== q); draw(true); }});
        return make('li', {}, make('span', {}, make('b', {textContent: q.name + ': '}), q.text), make('span', {}, d, ' ', b));
      })));
      box.replaceChildren(...rows); if (had) { const f = box.querySelector('[data-k="' + had + '"]') || bs.firstChild; if (f) f.focus(); }
    }
    box.addEventListener('keydown', e => { if (e.code === 'Escape') { if (asking) { asking = false; draw(true); } if (document.activeElement) document.activeElement.blur(); } e.stopPropagation(); });      // typing must not walk around
    setInterval(() => {
      if (stage) { const i = box.querySelector('.lv i'); if (i) i.style.width = Math.round(stage.level() * 100) + '%'; }
      if (voice) o.figure(voice.at && Object.assign({label: current.speaker + ' (speaker)'}, voice.at));
    }, 100);
    setInterval(() => draw(), 1000);
    function announce() {                       // on the start screen
      const list = document.getElementById('talksList'); list.hidden = !talks.length;
      list.replaceChildren(...talks.slice(0, 3).map(t => {
        const d = make('div', {}, make('b', {textContent: t.live ? 'A talk is on now: ' + t.title : 'Talk ' + when(t.starts_at) + ': ' + t.title}), 'With ' + t.speaker + (t.live ? '. Enter the gallery and press Listen.' : ', about ' + t.minutes + ' minutes. You can listen here in the gallery.'));
        if (t.about) d.append(make('p', {textContent: t.about}));
        if (!t.may_speak) d.append(make('p', {}, report(t)));
        return d;
      }));
      if (talks.length && !CLOUD.loggedIn()) { const a = make('a', {href: 'my.html', textContent: 'Log in', onclick: () => { try { localStorage.setItem('gallery-next', o.page); } catch (e) {} }}); list.append(make('p', {}, 'Are you the speaker? ', a, ' first.')); }
    }
    async function look() {                     // asks more often once the speaker can start, which is half an hour before the time
      clearTimeout(timer); let next = 300000;
      if (!document.hidden) try {
        const d = await ask('gallery_talks', {p_id: o.id}); clearTimeout(timer);
        if (d) { ahead = new Date(d.now) - Date.now(); talks = d.talks.filter(t => !t.hidden); announce(); draw(true); }
      } catch (e) { if (/^PGRST20/.test(e.code)) return; }          // the database does not have talks yet
      talks.forEach(t => { const left = starts(t) - now(); next = Math.min(next, t.live ? 60000 : left < 1800000 ? 20000 : left - 1800000); });
      timer = setTimeout(look, next);
    }
    document.addEventListener('visibilitychange', () => { if (!document.hidden) look(); });
    addEventListener('beforeunload', e => { if (stage) { e.preventDefault(); e.returnValue = ''; } });
    look();
    return {entered: () => draw(true), get talking() { return !!stage; }, key() {        // L: listen, or free the mouse to use the buttons
      if (box.hidden) { closed = ''; draw(true); if (box.hidden) return o.toast('No talk is on right now.'); }
      const t = pick(); if (!stage && !voice && t && t.live && !t.may_speak) return join(t);
      o.free(); const b = box.querySelector('button'); if (b) b.focus();
    }};
  }

  // ---- On my.html: planning the talks of one exhibition. o: {missing(): the database does not have talks yet} ----
  function plan(box, id, o) {
    const note = make('p', {className: 'small'}), list = make('div'), form = make('form'); note.setAttribute('role', 'status'); let editing = null;
    const field = v => { const d = new Date(v); return new Date(d - d.getTimezoneOffset() * 60000).toISOString().slice(0, 16); };
    const title = make('input', {required: true, maxLength: 120}), speaker = make('input', {required: true, maxLength: 60, autocomplete: 'off'}), at = make('input', {type: 'datetime-local', required: true}), minutes = make('input', {type: 'number', min: 5, max: 240, required: true}),
      email = make('input', {type: 'email', maxLength: 254, autocomplete: 'off'}), about = make('textarea', {maxLength: 600}), save = make('button', {className: 'primary'}), cancel = make('button', {type: 'button', textContent: 'Cancel'}), head = make('h3', {style: 'margin:20px 0 8px;font-size:17px'});
    const day2 = make('div', {className: 'two'}, make('label', {}, 'Starts (your own time zone)', at), make('label', {}, 'Length in minutes', minutes));
    form.append(head, make('label', {}, 'Title of the talk', title), make('label', {}, 'Name of the speaker', speaker), day2, make('label', {}, 'What it is about (optional)', about),
      make('label', {}, 'Email of the speaker, if it is not you. They log in with it to speak', email), make('div', {className: 'bar'}, save, cancel));
    box.replaceChildren(make('h2', {textContent: 'Talks'}), make('p', {className: 'small', textContent: 'Visitors see a talk on the start screen of this gallery, and in public galleries also on the home screen. To speak, open the gallery while logged in, up to half an hour before the start. Up to ' + MOST + ' people can listen at the same time. No email is sent.'}), note, list, form);
    function fill(t) {
      editing = t; head.textContent = t ? 'Change this talk' : 'Plan a talk'; save.textContent = t ? 'Save changes' : 'Plan this talk'; cancel.hidden = !t;
      const next = new Date(); next.setDate(next.getDate() + 1); next.setHours(18, 0, 0, 0);
      title.value = t ? t.title : ''; speaker.value = t ? t.speaker : ''; at.value = field(t ? t.starts_at : next); minutes.value = t ? t.minutes : 45; email.value = t && t.speaker_email || ''; about.value = t ? t.about : '';
    }
    async function load() {
      const d = await ask('gallery_talks', {p_id: id});
      list.replaceChildren(...(d ? d.talks : []).map(t => {
        const edit = make('button', {type: 'button', textContent: 'Change', onclick: () => { fill(t); title.focus(); }}), del = make('button', {type: 'button', className: 'danger', textContent: 'Delete'}); let sure = false;
        del.onclick = () => { if (!sure) { sure = true; del.textContent = 'Delete for good?'; return; } work(del, async () => { await ask('remove_talk', {p_talk: t.id}); if (editing && editing.id === t.id) fill(null); await load(); note.textContent = 'The talk is deleted.'; }); };
        return make('div', {className: 'bar row'}, make('span', {}, t.title, make('br'), make('span', {className: 'small', textContent: (t.hidden ? 'Hidden by the gallery owner. ' : '') + (t.live ? 'On now' : CLOUD.when(t.starts_at)) + ', ' + t.speaker + (t.speaker_email ? ' (' + t.speaker_email + ')' : '')})), make('span', {className: 'bar'}, edit, del));
      }));
      if (!list.children.length) list.append(make('p', {className: 'small', textContent: 'No talks are planned.'}));
    }
    async function work(b, f) { b.disabled = true; note.textContent = ''; try { await f(); } catch (e) { if (/^PGRST20/.test(e.code)) o.missing(); else note.textContent = e.message; } b.disabled = false; }
    form.onsubmit = e => { e.preventDefault(); work(save, async () => {
      await ask('save_talk', {p_exhibition: id, p_talk: editing && editing.id, p_title: title.value, p_speaker: speaker.value, p_starts: new Date(at.value).toISOString(), p_minutes: +minutes.value, p_about: about.value, p_email: email.value || null});
      const t = title.value; fill(null); await load(); note.textContent = 'Saved "' + t + '".';
    }); };
    cancel.onclick = () => fill(null);
    fill(null); work(save, load);
  }
  return {MOST, visit, plan};
})();
