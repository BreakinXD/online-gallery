// Small helpers shared by my.html and works.html
'use strict';
const $ = id => document.getElementById(id), here = location.href.split(/[?#]/)[0];
const sb = CLOUD.on ? supabase.createClient(CLOUD.url, CLOUD.key) : null;
const must = r => { if (r.error) throw r.error; return r.data; };
const say = (t, bad) => { $('msg').textContent = t; $('msg').className = bad ? 'bad' : ''; };
function make(tag, props, ...kids) { const e = Object.assign(document.createElement(tag), props); e.append(...kids); return e; }
function explain(e) {
  const m = e.message || String(e);
  if (e.code === '23505') return 'This link name is already taken. Choose another one.';
  if (/publications_check/.test(m)) return 'The closing date must be after the opening date.';
  if (/slug_check/.test(m)) return 'The link name can only have small letters, numbers and dashes, and needs 3 to 60 characters.';
  if (/row-level security.*"works"/i.test(m)) return 'You have reached the number of works one account can have.';
  if (/row-level security/i.test(m)) return 'You have reached the number of exhibitions one account can have.';
  if (/guests_email_check/.test(m)) return 'One of the invited email addresses is not complete. Put each address on its own line.';
  if (/^(PGRST20|42703|42P01)/.test(e.code)) return 'The database needs an update: run supabase/schema.sql again in Supabase.';
  return m;
}
// Runs a button's work, with the button switched off meanwhile, and shows what went wrong
async function run(btn, work) { btn.disabled = true; try { await work(); } catch (e) { say(explain(e), true); } btn.disabled = false; }
