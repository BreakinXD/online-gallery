-- Database setup for the online gallery (accounts, private drafts, publishing, home screen, private galleries, works from artists, guestbooks, weekly competition, gallery sizes, reports, talks).
-- In Supabase: SQL Editor > New query > paste this whole file > Run. It is safe to run again after an update.
-- Create your own account on my.html before you run it: the first account becomes the gallery owner. The result at the end shows who that is.

-- ---- Limits. Change the numbers here, or later in the Table Editor (table "limits"). ----
create table if not exists public.limits (
  id boolean primary key default true check (id),            -- there is only ever one row
  max_exhibitions int not null default 5,                    -- exhibitions per person
  max_bytes bigint not null default 100000000                -- stored files per person (100 MB; the whole free plan holds 1 GB)
);
alter table public.limits add column if not exists max_works int not null default 50;                    -- works per artist, on works.html
alter table public.limits add column if not exists anyone_can_publish boolean not null default false;    -- true: publishing needs no approval
alter table public.limits add column if not exists comments_per_hour int not null default 10;            -- guestbook entries per person, against spam
insert into public.limits default values on conflict do nothing;

-- ---- Who may publish. The gallery owner approves people on my.html. Everyone else can still make private drafts. ----
create table if not exists public.publishers (
  user_id uuid primary key references auth.users (id) on delete cascade,
  is_owner boolean not null default false,
  approved boolean not null default false,
  asked_at timestamptz
);
create unique index if not exists publishers_one_owner on public.publishers (is_owner) where is_owner;
insert into public.publishers (user_id, is_owner, approved)
  select u.id, true, true from auth.users u
  where u.email_confirmed_at is not null and not exists (select 1 from public.publishers where is_owner)
  order by u.created_at limit 1
  on conflict (user_id) do update set is_owner = true, approved = true;

-- ---- The sizes of gallery that people can rent. The gallery owner changes the numbers on my.html, or here in the Table Editor (table "plans"). ----
create table if not exists public.plans (
  id text primary key check (id ~ '^[a-z0-9-]{1,30}$'),
  place int not null default 0,                              -- the order in lists
  name text not null check (char_length(trim(name)) between 1 and 40),
  galleries int not null check (galleries between 1 and 100),              -- published at the same time
  rooms int not null check (rooms between 1 and 200),                      -- per gallery, and so are the next two
  floor_m2 int not null check (floor_m2 between 16 and 100000),            -- all rooms together, in square metres
  works int not null check (works between 1 and 2000),
  exhibitions int not null check (exhibitions between 1 and 500),          -- drafts and published ones together. Never less than in "limits"
  megabytes int not null check (megabytes between 1 and 100000),           -- stored files. Never less than in "limits"
  price numeric check (price >= 0),                          -- per month. Only a note for the gallery owner until payments exist: nobody else can see it
  currency text not null default 'USD'
);
insert into public.plans (id, place, name, galleries, rooms, floor_m2, works, exhibitions, megabytes, price) values
  ('small', 1, 'Small', 1, 3, 600, 15, 5, 100, 5), ('medium', 2, 'Medium', 1, 6, 1500, 40, 8, 250, 12),
  ('large', 3, 'Large', 2, 12, 3000, 100, 12, 500, 25), ('premium', 4, 'Premium', 5, 25, 6000, 250, 25, 1000, 50) on conflict do nothing;
-- Which size an approved person has. A payment service can fill in these columns later. Until then the gallery owner does it on my.html.
alter table public.publishers add column if not exists plan text references public.plans (id) on update cascade;      -- empty: no limits on size, like everyone approved before sizes existed
alter table public.publishers add column if not exists plan_until timestamptz;                                       -- the approval ends then and the galleries go offline. Empty: no end
alter table public.publishers add column if not exists asked_plan text references public.plans (id) on update cascade on delete set null;

-- ---- Private drafts: only the owner can see or change them. ----
create table if not exists public.exhibitions (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title text not null default 'My exhibition' check (char_length(title) <= 200),
  data json not null check (octet_length(data::text) <= 500000),       -- the same content as exhibition.json
  files jsonb not null default '{}' check (jsonb_typeof(files) = 'object' and octet_length(files::text) <= 200000),   -- file path in data -> stored file name
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists exhibitions_owner on public.exhibitions (owner);

-- ---- What visitors see: a copy of the draft, made when the owner presses Publish. ----
create table if not exists public.publications (
  exhibition_id uuid primary key references public.exhibitions (id) on delete cascade,
  slug text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,58}[a-z0-9]$'),
  title text not null,
  data json not null,
  files jsonb not null,
  opens_at timestamptz,                                       -- empty: open right away
  closes_at timestamptz,                                      -- empty: no end
  published_at timestamptz not null default now(),
  check (closes_at is null or closes_at > coalesce(opens_at, '-infinity'))
);
-- What a gallery's card on the home screen shows, and who may see it. A picture for the card is stored next to the exhibition's files.
alter table public.publications add column if not exists private boolean not null default false;          -- true: only the owner and the guests below
alter table public.publications add column if not exists is_main boolean not null default false;          -- the large one at the top of the home screen
alter table public.publications add column if not exists host text not null default '' check (char_length(host) <= 60);
alter table public.publications add column if not exists cover text check (cover ~ '^[0-9a-f]{40}\.jpg$');
alter table public.publications add column if not exists works int not null default 0;
alter table public.publications add column if not exists rooms int not null default 0;
create unique index if not exists publications_one_main on public.publications (is_main) where is_main;
update public.publications set rooms = json_array_length(data -> 'rooms'), works = case when json_typeof(data -> 'art') = 'array' then json_array_length(data -> 'art') else 0 end
  where rooms = 0 and json_typeof(data -> 'rooms') = 'array';       -- exhibitions published before the home screen existed

-- ---- People invited to a private gallery. They see it on the home screen when they log in with this email address. ----
create table if not exists public.guests (
  exhibition_id uuid not null references public.exhibitions (id) on delete cascade,
  email text not null check (email = lower(email) and email ~ '^[^@[:space:]]+@[^@[:space:]]+$' and char_length(email) <= 254),
  primary key (exhibition_id, email)
);

-- ---- Works that artists upload. An artist sees only their own, an exhibition's owner also sees what was sent to them. ----
create table if not exists public.works (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references auth.users (id) on delete cascade,
  type text not null default '' check (type in ('', 'photo', 'video', 'sculpture')),      -- the same types as in exhibition.json, empty: painting
  file text not null check (file ~ '^[0-9a-f]{40}\.[a-z0-9]{2,4}$'),                       -- stored as "<owner>/<file>" in the bucket "works"
  title text not null check (char_length(title) between 1 and 200),
  artist text not null check (char_length(artist) between 1 and 200),
  year text not null default '' check (char_length(year) <= 40),
  medium text not null default '' check (char_length(medium) <= 200),
  about text not null default '' check (char_length(about) <= 3000),
  price text not null default '' check (char_length(price) <= 100),
  contact text not null default '' check (char_length(contact) <= 200),
  height numeric check (height between 0.05 and 10),                                       -- real height in metres, empty: not given
  has_rights boolean not null check (has_rights),                                          -- the artist confirmed they may show this work
  created_at timestamptz not null default now()
);
create index if not exists works_owner on public.works (owner);

-- An exhibition with a row here accepts works from everyone who has the link with this code.
create table if not exists public.invitations (
  exhibition_id uuid primary key references public.exhibitions (id) on delete cascade,
  code uuid not null unique default gen_random_uuid()
);

create table if not exists public.submissions (
  id uuid primary key default gen_random_uuid(),
  work_id uuid not null references public.works (id) on delete cascade,
  exhibition_id uuid not null references public.exhibitions (id) on delete cascade,
  exhibition_title text not null,                             -- as it was when the work was sent, because the artist cannot read the draft
  status text not null default 'sent' check (status in ('sent', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  unique (work_id, exhibition_id)
);
create index if not exists submissions_exhibition on public.submissions (exhibition_id);

-- ---- Guestbook entries of published galleries. Visitors only ever get the name, text and date, never the account behind them. ----
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  exhibition_id uuid not null references public.exhibitions (id) on delete cascade,
  author uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  body text not null check (char_length(body) between 1 and 1000),
  private boolean not null,                                   -- written while the gallery was private: stays hidden from new visitors if the gallery opens for everyone
  created_at timestamptz not null default now()
);
create index if not exists comments_exhibition on public.comments (exhibition_id, created_at desc);
create index if not exists comments_author on public.comments (author, created_at);

-- ---- Talks in a gallery, see further down ----
create table if not exists public.talks (
  id uuid primary key default gen_random_uuid(),
  exhibition_id uuid not null references public.exhibitions (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  speaker text not null check (char_length(speaker) between 1 and 60),
  speaker_email text check (speaker_email = lower(speaker_email) and speaker_email ~ '^[^@[:space:]]+@[^@[:space:]]+$' and char_length(speaker_email) <= 254),   -- this account may speak too, besides the gallery's maker
  about text not null default '' check (char_length(about) <= 600),
  starts_at timestamptz not null,
  minutes int not null default 45 check (minutes between 5 and 240),
  run uuid,                                                   -- the browser tab that is speaking
  live_by uuid references auth.users (id) on delete set null,
  live_seen timestamptz,                                      -- when that tab last said it is still there
  ended_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists talks_exhibition on public.talks (exhibition_id, starts_at);
create index if not exists talks_starts on public.talks (starts_at);
-- A listener's note waits here for a few seconds until the speaker's browser answers. Both notes contain internet addresses, so they are erased right away.
create table if not exists public.talk_knocks (
  id uuid primary key default gen_random_uuid(),
  talk_id uuid not null references public.talks (id) on delete cascade,
  run uuid not null,
  network text,
  offer text not null check (char_length(offer) <= 12000),
  answer text check (char_length(answer) <= 12000),
  created_at timestamptz not null default now()
);
create index if not exists talk_knocks_run on public.talk_knocks (run, created_at);
alter table public.talks enable row level security;                  -- no rules for these two: only the functions below can read or change them
alter table public.talk_knocks enable row level security;
revoke all on public.talks, public.talk_knocks from anon, authenticated;

-- ---- Reports, and what the gallery owner has hidden because of them (reports.html). Hiding never deletes anything, so it can be undone. ----
-- A target is 'gallery:<exhibition>', 'work:<exhibition>/<stored file>' (a work that hangs in a gallery), 'comment:<guestbook entry>', 'talk:<talk>' or 'entry:<work>' (a work in the weekly competition).
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  target text not null,
  exhibition_id uuid references public.exhibitions (id) on delete cascade,      -- something that is deleted takes its reports with it
  comment_id uuid references public.comments (id) on delete cascade,
  work_id uuid references public.works (id) on delete cascade,
  title text not null,                                        -- what was reported: the title, or the text of the message
  reason text not null check (reason in ('copyright', 'privacy', 'hate', 'adult', 'illegal', 'spam', 'other')),
  details text not null default '' check (char_length(details) <= 2000),
  contact text not null default '' check (char_length(contact) <= 200),
  reporter uuid references auth.users (id) on delete set null,                    -- empty: reported without logging in
  network text,                                               -- a fingerprint of the internet address, against floods of reports. Erased after a day
  state text not null default 'open' check (state in ('open', 'hidden', 'kept')),
  created_at timestamptz not null default now(),
  closed_at timestamptz
);
create index if not exists reports_target on public.reports (target);
create index if not exists reports_exhibition on public.reports (exhibition_id);
create index if not exists reports_time on public.reports (created_at);
create table if not exists public.hidden (
  id uuid primary key default gen_random_uuid(),
  target text not null,
  exhibition_id uuid references public.exhibitions (id) on delete cascade,
  comment_id uuid references public.comments (id) on delete cascade,
  work_id uuid references public.works (id) on delete cascade,
  title text not null,
  file text,                                                  -- the stored file of a work that hangs in a gallery
  cover text,                                                 -- the gallery's picture on the home screen at that moment, because it may show the same work
  note text not null default '' check (char_length(note) <= 500),                -- the person whose gallery, work or message it is can read this
  created_at timestamptz not null default now(),
  undone_at timestamptz                                       -- filled in: on show again
);
create unique index if not exists hidden_now on public.hidden (target) where undone_at is null;
create index if not exists hidden_exhibition on public.hidden (exhibition_id) where undone_at is null;
create table if not exists public.report_settings (
  id boolean primary key default true check (id),            -- there is only ever one row
  per_account int not null default 10,                       -- reports an hour from one account
  per_network int not null default 5,                        -- and without logging in, from one internet connection
  without_account int not null default 30,                   -- and from everyone who is not logged in together
  keep_days int not null default 180,                        -- finished reports are deleted after this
  salt uuid not null default gen_random_uuid()
);
insert into public.report_settings default values on conflict do nothing;

create or replace function public.set_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := clock_timestamp(); return new; end $$;
drop trigger if exists exhibitions_updated on public.exhibitions;
create trigger exhibitions_updated before update on public.exhibitions for each row execute function public.set_updated_at();

-- ---- Helpers for the rules below ----
create or replace function public.owns_exhibition(p_id text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.exhibitions e where e.id::text = p_id and e.owner = auth.uid())
$$;
-- The size this person has right now. Nothing for the gallery owner, and for people without a size.
create or replace function public.plan_of(p_user uuid) returns public.plans language sql stable security definer set search_path = '' as $$
  select l.* from public.publishers p join public.plans l on l.id = p.plan
  where p.user_id = p_user and p.approved and not p.is_owner and (p.plan_until is null or p.plan_until > now())
$$;
create or replace function public.my_max_exhibitions() returns int language sql stable security definer set search_path = '' as $$
  select greatest(l.max_exhibitions, (public.plan_of(auth.uid())).exhibitions) from public.limits l
$$;
create or replace function public.my_max_bytes() returns bigint language sql stable security definer set search_path = '' as $$
  select greatest(l.max_bytes, (public.plan_of(auth.uid())).megabytes * 1000000::bigint) from public.limits l
$$;
create or replace function public.can_add_exhibition() returns boolean language sql stable security definer set search_path = '' as $$
  select (select count(*) from public.exhibitions e where e.owner = auth.uid()) < public.my_max_exhibitions()
$$;
create or replace function public.my_storage() returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce(sum((o.metadata ->> 'size')::bigint), 0)::bigint from storage.objects o
  where (o.bucket_id = 'exhibitions' and split_part(o.name, '/', 1) in (select e.id::text from public.exhibitions e where e.owner = auth.uid()))
    or (o.bucket_id = 'works' and split_part(o.name, '/', 1) = auth.uid()::text)
$$;
create or replace function public.has_storage_left() returns boolean language sql stable security definer set search_path = '' as $$
  select public.my_storage() < public.my_max_bytes()
$$;
create or replace function public.is_open(p_opens timestamptz, p_closes timestamptz) returns boolean language sql stable set search_path = '' as $$
  select (p_opens is null or p_opens <= now()) and (p_closes is null or p_closes > now())
$$;
create or replace function public.may_publish(p_user uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select (select anyone_can_publish from public.limits) or exists (select 1 from public.publishers p where p.user_id = p_user and p.approved and (p.plan_until is null or p.plan_until > now()))
$$;
create or replace function public.may_visit(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.publications p where p.exhibition_id = p_id and not p.private) or public.owns_exhibition(p_id::text)
    or exists (select 1 from public.guests g join auth.users u on lower(u.email) = g.email where g.exhibition_id = p_id and u.id = auth.uid() and u.email_confirmed_at is not null)
$$;
create or replace function public.is_hidden(p_target text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.hidden h where h.target = p_target and h.undone_at is null)
$$;
create or replace function public.file_is_on_show(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.publications p join public.exhibitions e on e.id = p.exhibition_id
    where p.exhibition_id::text = split_part(p_name, '/', 1) and public.may_publish(e.owner) and public.is_open(p.opens_at, p.closes_at) and public.may_visit(p.exhibition_id)
      and not public.is_hidden('gallery:' || p.exhibition_id)
      and not exists (select 1 from public.hidden h where h.exhibition_id = p.exhibition_id and h.undone_at is null and split_part(p_name, '/', 2) in (h.file, h.cover))
      and (p.cover = split_part(p_name, '/', 2) or exists (select 1 from jsonb_each_text(p.files) f where f.value = split_part(p_name, '/', 2))))
$$;

create or replace function public.can_add_work() returns boolean language sql stable security definer set search_path = '' as $$
  select (select count(*) from public.works w where w.owner = auth.uid()) < (select max_works from public.limits)
$$;
create or replace function public.owns_work(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.works w where w.id = p_id and w.owner = auth.uid())
$$;
create or replace function public.work_sent_to_me(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.submissions s join public.exhibitions e on e.id = s.exhibition_id
    where s.work_id = p_id and s.status <> 'declined' and e.owner = auth.uid())
$$;
create or replace function public.work_file_sent_to_me(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.works w where w.owner::text = split_part(p_name, '/', 1) and w.file = split_part(p_name, '/', 2) and public.work_sent_to_me(w.id))
$$;

-- Is this gallery published and open, and may this visitor see it? The same rules as for its files.
create or replace function public.can_see_gallery(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.publications p join public.exhibitions e on e.id = p.exhibition_id
    where p.exhibition_id = p_id and public.may_publish(e.owner) and public.is_open(p.opens_at, p.closes_at) and public.may_visit(p_id) and not public.is_hidden('gallery:' || p_id))
$$;

-- ---- Who can do what ----
alter table public.limits enable row level security;
alter table public.exhibitions enable row level security;
alter table public.publications enable row level security;
alter table public.publishers enable row level security;              -- no rules for these two: only the functions below can read or change them
alter table public.plans enable row level security;
alter table public.works enable row level security;
alter table public.invitations enable row level security;
alter table public.submissions enable row level security;
alter table public.guests enable row level security;
alter table public.comments enable row level security;                -- no rules for this and the next three: only the functions below can read or change them
alter table public.reports enable row level security;
alter table public.hidden enable row level security;
alter table public.report_settings enable row level security;
revoke all on public.limits, public.exhibitions, public.publications, public.publishers, public.plans, public.works, public.invitations, public.submissions, public.guests, public.comments, public.reports, public.hidden, public.report_settings from anon, authenticated;
grant select on public.limits to authenticated;
grant select, delete on public.exhibitions to authenticated;
grant insert (title, data, files), update (title, data, files) on public.exhibitions to authenticated;
grant select, delete on public.publications to authenticated;         -- publishing itself goes through publish_exhibition below
grant select on public.guests to authenticated;                       -- the list is changed by publish_exhibition below
grant select, delete on public.works to authenticated;
grant insert (type, file, title, artist, year, medium, about, price, contact, height, has_rights), update (title, artist, year, medium, about, price, contact, height) on public.works to authenticated;
grant select, delete on public.invitations to authenticated;
grant insert (exhibition_id) on public.invitations to authenticated;
grant select, delete on public.submissions to authenticated;          -- sending itself goes through send_work below
grant update (status) on public.submissions to authenticated;

drop policy if exists "limits: read" on public.limits;
create policy "limits: read" on public.limits for select to authenticated using (true);
drop policy if exists "exhibitions: read own" on public.exhibitions;
create policy "exhibitions: read own" on public.exhibitions for select to authenticated using (owner = (select auth.uid()));
drop policy if exists "exhibitions: add own" on public.exhibitions;
create policy "exhibitions: add own" on public.exhibitions for insert to authenticated with check (owner = (select auth.uid()) and public.can_add_exhibition());
drop policy if exists "exhibitions: change own" on public.exhibitions;
create policy "exhibitions: change own" on public.exhibitions for update to authenticated using (owner = (select auth.uid())) with check (owner = (select auth.uid()));
drop policy if exists "exhibitions: delete own" on public.exhibitions;
create policy "exhibitions: delete own" on public.exhibitions for delete to authenticated using (owner = (select auth.uid()));
drop policy if exists "publications: read own" on public.publications;
create policy "publications: read own" on public.publications for select to authenticated using (public.owns_exhibition(exhibition_id::text));
drop policy if exists "publications: take down own" on public.publications;
create policy "publications: take down own" on public.publications for delete to authenticated using (public.owns_exhibition(exhibition_id::text));

drop policy if exists "guests: read own list" on public.guests;
create policy "guests: read own list" on public.guests for select to authenticated using (public.owns_exhibition(exhibition_id::text));

drop policy if exists "works: read own or sent to me" on public.works;
create policy "works: read own or sent to me" on public.works for select to authenticated using (owner = (select auth.uid()) or public.work_sent_to_me(id));
drop policy if exists "works: add own" on public.works;
create policy "works: add own" on public.works for insert to authenticated with check (owner = (select auth.uid()) and public.can_add_work());
drop policy if exists "works: change own" on public.works;
create policy "works: change own" on public.works for update to authenticated using (owner = (select auth.uid())) with check (owner = (select auth.uid()));
drop policy if exists "works: delete own" on public.works;
create policy "works: delete own" on public.works for delete to authenticated using (owner = (select auth.uid()));
drop policy if exists "invitations: own exhibitions" on public.invitations;
create policy "invitations: own exhibitions" on public.invitations for all to authenticated using (public.owns_exhibition(exhibition_id::text)) with check (public.owns_exhibition(exhibition_id::text));
drop policy if exists "submissions: read own" on public.submissions;
create policy "submissions: read own" on public.submissions for select to authenticated using (public.owns_work(work_id) or public.owns_exhibition(exhibition_id::text));
drop policy if exists "submissions: decide" on public.submissions;
create policy "submissions: decide" on public.submissions for update to authenticated using (public.owns_exhibition(exhibition_id::text)) with check (public.owns_exhibition(exhibition_id::text));
drop policy if exists "submissions: take back" on public.submissions;
create policy "submissions: take back" on public.submissions for delete to authenticated using (status = 'sent' and public.owns_work(work_id));

-- ---- Asking for, and giving, permission to publish ----
create or replace function public.publishing_status() returns text language sql stable security definer set search_path = '' as $$
  select case
    when exists (select 1 from public.publishers p where p.user_id = auth.uid() and p.is_owner) then 'owner'
    when public.may_publish(auth.uid()) then 'yes'
    when exists (select 1 from public.publishers p where p.user_id = auth.uid() and p.asked_at is not null) then 'asked'
    else 'no' end
$$;
drop function if exists public.ask_to_publish();                      -- the three versions before gallery sizes
drop function if exists public.set_publisher(uuid, boolean);
drop function if exists public.list_people();
create or replace function public.ask_to_publish(p_plan text default null) returns void language sql security definer set search_path = '' as $$
  insert into public.publishers as p (user_id, asked_at, asked_plan) values (auth.uid(), now(), p_plan)
    on conflict (user_id) do update set asked_at = coalesce(p.asked_at, now()), asked_plan = excluded.asked_plan
$$;
-- Why this exhibition does not fit into this size, or null when it does
create or replace function public.plan_problem(p_plan public.plans, p_data json) returns text language plpgsql stable set search_path = '' as $$
declare n int := json_array_length(p_data -> 'rooms'); w int := case when json_typeof(p_data -> 'art') = 'array' then json_array_length(p_data -> 'art') else 0 end; area numeric;
begin
  if n > p_plan.rooms then return format('it has %s rooms, and "%s" allows %s', n, p_plan.name, p_plan.rooms); end if;
  if w > p_plan.works then return format('it has %s works, and "%s" allows %s', w, p_plan.name, p_plan.works); end if;
  if exists (select 1 from json_array_elements(p_data -> 'rooms') r where json_typeof(r -> 'w') is distinct from 'number' or json_typeof(r -> 'd') is distinct from 'number') then return 'one of its rooms has no width or length'; end if;
  select sum(abs((r ->> 'w')::numeric * (r ->> 'd')::numeric)) into area from json_array_elements(p_data -> 'rooms') r;
  if area > p_plan.floor_m2 then return format('its rooms have %s m² of floor together, and "%s" allows %s m²', ceil(area), p_plan.name, p_plan.floor_m2); end if;
  return null;
end $$;
-- too_big: something this person published before does not fit into their size. It stays online, but they cannot publish a new version of it.
create or replace function public.list_people() returns table (id uuid, email text, approved boolean, asked_at timestamptz, on_show bigint, plan text, plan_until timestamptz, asked_plan text, too_big boolean)
language sql stable security definer set search_path = '' as $$
  select u.id, u.email::text, coalesce(p.approved, false), p.asked_at, x.n, p.plan, p.plan_until, p.asked_plan, coalesce(p.approved and (x.n > l.galleries or x.big), false)
  from auth.users u left join public.publishers p on p.user_id = u.id left join public.plans l on l.id = p.plan
    cross join lateral (select count(*) as n, bool_or(l.id is not null and public.plan_problem(l, v.data) is not null) as big from public.publications v join public.exhibitions e on e.id = v.exhibition_id where e.owner = u.id) x
  where public.publishing_status() = 'owner' and u.email_confirmed_at is not null and not coalesce(p.is_owner, false)
  order by (p.asked_at is not null) desc, u.created_at desc limit 500
$$;
create or replace function public.set_publisher(p_user uuid, p_approved boolean, p_plan text default null, p_until timestamptz default null) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  if not p_approved then p_plan := null; p_until := null; end if;
  if p_until <= now() then raise exception 'The last day must be in the future.'; end if;
  insert into public.publishers (user_id, approved, plan, plan_until) values (p_user, p_approved, p_plan, p_until)
    on conflict (user_id) do update set approved = excluded.approved, plan = excluded.plan, plan_until = excluded.plan_until, asked_at = null, asked_plan = null where not publishers.is_owner;
end $$;

-- ---- Sending a work to an exhibition, with the code from the artists' link ----
create or replace function public.get_invitation(p_code uuid) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', e.id, 'title', e.title) from public.invitations i join public.exhibitions e on e.id = i.exhibition_id where i.code = p_code
$$;
create or replace function public.send_work(p_code uuid, p_work uuid) returns void language plpgsql security definer set search_path = '' as $$
declare e public.exhibitions;
begin
  select x.* into e from public.exhibitions x join public.invitations i on i.exhibition_id = x.id where i.code = p_code;
  if not found then raise exception 'This exhibition does not take new works any more.'; end if;
  if not public.owns_work(p_work) then raise exception 'This work was not found in your account.'; end if;
  insert into public.submissions (work_id, exhibition_id, exhibition_title) values (p_work, e.id, e.title) on conflict do nothing;
end $$;

-- ---- Publish, or change the settings. p_content = true also copies the latest draft. The last four keep what they were when they are left out. ----
drop function if exists public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean);      -- the version before the home screen
create or replace function public.publish_exhibition(p_id uuid, p_slug text, p_opens timestamptz default null, p_closes timestamptz default null, p_content boolean default true,
  p_private boolean default null, p_host text default null, p_cover text default null, p_guests text[] default null)
returns void language plpgsql security definer set search_path = '' as $$
declare e public.exhibitions; size public.plans; is_new boolean; problem text;
begin
  select * into e from public.exhibitions x where x.id = p_id and x.owner = auth.uid();
  if not found then raise exception 'This exhibition was not found in your account.'; end if;
  if not public.may_publish(auth.uid()) then raise exception 'Your account needs approval from the gallery before it can publish.'; end if;
  perform pg_advisory_xact_lock(hashtext(auth.uid()::text));             -- one at a time per person, so the number of galleries holds
  is_new := not exists (select 1 from public.publications p where p.exhibition_id = p_id);
  if p_content or is_new then
    if json_typeof(e.data -> 'rooms') is distinct from 'array' or json_array_length(e.data -> 'rooms') = 0 then
      raise exception 'Open this exhibition in the editor and save it online before you publish it.';
    end if;
    if not (select anyone_can_publish from public.limits) then size := public.plan_of(auth.uid()); end if;
    if size.id is not null then
      if is_new and (select count(*) from public.publications p join public.exhibitions x on x.id = p.exhibition_id where x.owner = auth.uid()) >= size.galleries then
        raise exception 'Your size "%" allows % published at the same time. Take another one offline first, or ask for a larger size.', size.name, case when size.galleries = 1 then '1 gallery' else size.galleries || ' galleries' end;
      end if;
      problem := public.plan_problem(size, e.data);
      if problem is not null then raise exception 'This exhibition is too large to publish: %. Make it smaller in the editor, or ask for a larger size.', problem; end if;
    end if;
    insert into public.publications as p (exhibition_id, slug, title, data, files, opens_at, closes_at, private, rooms, works)
    values (e.id, p_slug, e.title, e.data, e.files, p_opens, p_closes, coalesce(p_private, false), json_array_length(e.data -> 'rooms'),
      case when json_typeof(e.data -> 'art') = 'array' then json_array_length(e.data -> 'art') else 0 end)
    on conflict (exhibition_id) do update set slug = excluded.slug, title = excluded.title, data = excluded.data, files = excluded.files,
      opens_at = excluded.opens_at, closes_at = excluded.closes_at, published_at = now(), rooms = excluded.rooms, works = excluded.works;
  end if;
  update public.publications p set slug = p_slug, opens_at = p_opens, closes_at = p_closes, private = coalesce(p_private, p.private), host = coalesce(trim(p_host), p.host),
    cover = coalesce(p_cover, p.cover), is_main = p.is_main and not coalesce(p_private, p.private) where p.exhibition_id = p_id;
  if p_guests is not null then
    if cardinality(p_guests) > 200 then raise exception 'A private gallery can have up to 200 guests.'; end if;
    delete from public.guests g where g.exhibition_id = p_id;
    insert into public.guests (exhibition_id, email) select distinct p_id, lower(trim(x)) from unnest(p_guests) x where trim(x) <> '';
  end if;
end $$;

-- ---- The home screen: the main gallery, all other public galleries (24 at a time), and the private ones you are invited to. ----
create or replace function public.gallery_card(p public.publications) returns json language sql stable set search_path = '' as $$
  select json_build_object('id', p.exhibition_id, 'slug', p.slug, 'title', p.title, 'subtitle', left(p.data -> 'exhibition' ->> 'subtitle', 200), 'host', p.host,
    'cover', case when not exists (select 1 from public.hidden h where h.exhibition_id = p.exhibition_id and h.undone_at is null and h.cover = p.cover) then p.cover end, 'works', p.works, 'rooms', p.rooms, 'opens_at', p.opens_at, 'closes_at', p.closes_at)
$$;
create or replace function public.list_galleries(p_offset int default 0) returns json language sql stable security definer set search_path = '' as $$
  with open as (
    select p.exhibition_id, p.is_main, p.published_at from public.publications p join public.exhibitions e on e.id = p.exhibition_id
    where not p.private and public.is_open(p.opens_at, p.closes_at) and public.may_publish(e.owner) and not public.is_hidden('gallery:' || p.exhibition_id)
  ), page as (
    select o.exhibition_id, row_number() over (order by o.published_at desc, o.exhibition_id) as n from open o where not o.is_main
    order by n limit 25 offset greatest(p_offset, 0)
  )
  select json_build_object(
    'main', (select public.gallery_card(p) from public.publications p join open o using (exhibition_id) where o.is_main),
    'list', (select coalesce(json_agg(public.gallery_card(p) order by g.n), '[]') from page g join public.publications p using (exhibition_id) where g.n <= greatest(p_offset, 0) + 24),
    'more', (select count(*) > 24 from page))
$$;
create or replace function public.list_private_galleries() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(public.gallery_card(p) order by p.published_at desc), '[]') from public.publications p join public.exhibitions e on e.id = p.exhibition_id
  where p.private and (p.closes_at is null or p.closes_at > now()) and public.may_publish(e.owner) and public.may_visit(p.exhibition_id) and not public.is_hidden('gallery:' || p.exhibition_id)
$$;
create or replace function public.set_main_gallery(p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  update public.publications set is_main = false where is_main;
  if p_id is null then return; end if;
  update public.publications p set is_main = true where p.exhibition_id = p_id and not p.private and public.owns_exhibition(p_id::text);
  if not found then raise exception 'Publish this exhibition for everyone first.'; end if;
end $$;

-- ---- One exhibition by its link. The content is left out unless it is open, and strangers learn nothing about a private one. ----
-- What a reported or hidden work is called in this database: its stored file, or a fingerprint of its label when it has no file
create or replace function public.work_key(p_art json, p_files jsonb) returns text language sql immutable set search_path = '' as $$
  select coalesce(p_files ->> case p_art ->> 'type' when 'video' then p_art ->> 'video' when 'sculpture' then p_art ->> 'model' else p_art ->> 'img' end,
    't-' || md5(coalesce(p_art ->> 'title', '') || chr(10) || coalesce(p_art ->> 'artist', '')))
$$;
-- The content of a gallery without the works that the gallery owner has hidden
create or replace function public.shown_data(p public.publications) returns json language plpgsql stable set search_path = '' as $$
begin
  if json_typeof(p.data -> 'art') is distinct from 'array' or not exists (select 1 from public.hidden h where h.exhibition_id = p.exhibition_id and h.undone_at is null and h.target like 'work:%') then return p.data; end if;
  return (select jsonb_set(p.data::jsonb, '{art}', coalesce(jsonb_agg(a.value::jsonb order by a.ordinality) filter (where not public.is_hidden('work:' || p.exhibition_id || '/' || public.work_key(a.value, p.files))), '[]'))
    from json_array_elements(p.data -> 'art') with ordinality a)::json;
end $$;
create or replace function public.shown_files(p public.publications) returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(f.key, f.value), '{}') from jsonb_each_text(p.files) f
  where not exists (select 1 from public.hidden h where h.exhibition_id = p.exhibition_id and h.undone_at is null and h.file = f.value)
$$;
-- The gallery owner can look inside a gallery that was reported or hidden, also when it is private or closed. Not because of a guestbook message or a talk: the report has a copy of that.
create or replace function public.can_review(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select public.publishing_status() = 'owner' and (
    exists (select 1 from public.reports r where r.exhibition_id = p_id and r.state = 'open' and r.comment_id is null and r.target not like 'talk:%')
    or exists (select 1 from public.hidden h where h.exhibition_id = p_id and h.undone_at is null and h.comment_id is null and h.target not like 'talk:%'))
$$;
drop function if exists public.get_exhibition(text);                  -- the version before reports
create or replace function public.get_exhibition(p_slug text, p_review boolean default false) returns json language sql stable security definer set search_path = '' as $$
  select case when p_review and public.can_review(p.exhibition_id) then json_build_object('status', 'open', 'title', p.title, 'id', p.exhibition_id, 'data', p.data, 'files', p.files)
    when not public.may_visit(p.exhibition_id) then json_build_object('status', 'private')
    when public.is_hidden('gallery:' || p.exhibition_id) then json_build_object('status', 'hidden')
    when public.is_open(p.opens_at, p.closes_at)
    then json_build_object('status', 'open', 'title', p.title, 'closes_at', p.closes_at, 'id', p.exhibition_id, 'data', public.shown_data(p), 'files', public.shown_files(p))
    else json_build_object('status', case when p.closes_at <= now() then 'closed' else 'soon' end, 'title', p.title, 'opens_at', p.opens_at, 'closes_at', p.closes_at) end
  from public.publications p join public.exhibitions e on e.id = p.exhibition_id where p.slug = p_slug and (public.may_publish(e.owner) or (p_review and public.can_review(p.exhibition_id)))
$$;

-- ---- The guestbook. Everyone who can see the gallery reads it, and people who are logged in can write. ----
-- Entries can be removed by the person who wrote them, the person whose gallery it is, and the owner of the whole site (in galleries they can see).
create or replace function public.can_moderate(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select public.owns_exhibition(p_id::text) or (public.publishing_status() = 'owner' and public.can_see_gallery(p_id))
$$;
create or replace function public.list_comments(p_id uuid, p_before timestamptz default null) returns json language plpgsql stable security definer set search_path = '' as $$
declare moderator boolean := public.can_moderate(p_id); visible boolean := public.can_see_gallery(p_id); secret boolean;
begin
  if not visible and not moderator then return null; end if;
  select p.private into secret from public.publications p where p.exhibition_id = p_id;
  return (with readable as (
    select c.*, coalesce(c.author = auth.uid(), false) as mine, c.private and not coalesce(secret, true) as hidden, public.is_hidden('comment:' || c.id) as taken_down
    from public.comments c where c.exhibition_id = p_id
  ), allowed as (select * from readable r where not (r.hidden or r.taken_down) or r.mine or moderator),
  page as (select * from allowed a where p_before is null or a.created_at < p_before order by a.created_at desc limit 31)
  select json_build_object('count', (select count(*) from allowed), 'can_write', visible and auth.uid() is not null, 'more', (select count(*) > 30 from page),
    'list', (select coalesce(json_agg(json_build_object('id', x.id, 'name', x.name, 'body', x.body, 'created_at', x.created_at, 'host', x.author = e.owner,
      'hidden', x.hidden, 'taken_down', x.taken_down, 'mine', x.mine, 'can_remove', x.mine or moderator) order by x.created_at desc), '[]')
      from (select * from page order by created_at desc limit 30) x join public.exhibitions e on e.id = x.exhibition_id)));
end $$;
create or replace function public.add_comment(p_id uuid, p_name text, p_body text) returns json language plpgsql security definer set search_path = '' as $$
declare who text := trim(regexp_replace(p_name, '\s+', ' ', 'g')); words text := regexp_replace(regexp_replace(p_body, '^\s+|\s+$', '', 'g'), '\n\s*\n\s*', E'\n\n', 'g');
begin
  if not exists (select 1 from auth.users u where u.id = auth.uid() and u.email_confirmed_at is not null) then raise exception 'Log in to write in the guestbook.'; end if;
  if not public.can_see_gallery(p_id) then raise exception 'This gallery is not open at the moment.'; end if;
  if coalesce(who, '') = '' or coalesce(words, '') = '' then raise exception 'Fill in a name and a message.'; end if;
  if char_length(who) > 40 or char_length(words) > 1000 then raise exception 'The name can have 40 characters and the message 1000.'; end if;
  perform pg_advisory_xact_lock(hashtext(auth.uid()::text));             -- one at a time per person, so the limit below holds
  if (select count(*) from public.comments c where c.author = auth.uid() and c.created_at > now() - interval '1 hour') >= (select comments_per_hour from public.limits) then
    raise exception 'You have written a lot in the last hour. Try again later.';
  end if;
  insert into public.comments (exhibition_id, author, name, body, private) select p_id, auth.uid(), who, words, p.private from public.publications p where p.exhibition_id = p_id;
  return 'true';
end $$;
create or replace function public.remove_comment(p_id uuid) returns json language plpgsql security definer set search_path = '' as $$
begin
  delete from public.comments c where c.id = p_id and (c.author = auth.uid() or public.can_moderate(c.exhibition_id));
  return to_json(found);
end $$;

revoke execute on function public.plan_of(uuid), public.plan_problem(public.plans, json), public.my_max_exhibitions(), public.my_max_bytes(), public.set_updated_at(), public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(),
  public.is_open(timestamptz, timestamptz), public.file_is_on_show(text), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean, boolean, text, text, text[]), public.get_exhibition(text, boolean),
  public.may_visit(uuid), public.gallery_card(public.publications), public.list_galleries(int), public.list_private_galleries(), public.set_main_gallery(uuid),
  public.may_publish(uuid), public.can_add_work(), public.owns_work(uuid), public.work_sent_to_me(uuid), public.work_file_sent_to_me(text), public.publishing_status(), public.ask_to_publish(text),
  public.list_people(), public.set_publisher(uuid, boolean, text, timestamptz), public.get_invitation(uuid), public.send_work(uuid, uuid),
  public.is_hidden(text), public.work_key(json, jsonb), public.shown_data(public.publications), public.shown_files(public.publications), public.can_review(uuid),
  public.can_see_gallery(uuid), public.can_moderate(uuid), public.list_comments(uuid, timestamptz), public.add_comment(uuid, text, text), public.remove_comment(uuid) from public, anon, authenticated;
grant execute on function public.add_comment(uuid, text, text), public.remove_comment(uuid) to authenticated;
grant execute on function public.list_comments(uuid, timestamptz) to anon, authenticated;
grant execute on function public.can_add_work(), public.owns_work(uuid), public.work_sent_to_me(uuid), public.work_file_sent_to_me(text), public.publishing_status(), public.ask_to_publish(text),
  public.list_people(), public.set_publisher(uuid, boolean, text, timestamptz), public.send_work(uuid, uuid) to authenticated;
grant execute on function public.get_invitation(uuid) to anon, authenticated;
grant execute on function public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean, boolean, text, text, text[]),
  public.list_private_galleries(), public.set_main_gallery(uuid) to authenticated;
grant execute on function public.file_is_on_show(text), public.get_exhibition(text, boolean), public.list_galleries(int) to anon, authenticated;

-- ---- Files: two private buckets. Names are "<exhibition id>/<fingerprint>.<type>" in "exhibitions" and "<artist id>/<fingerprint>.<type>" in "works". A stored file never changes. ----
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('exhibitions', 'exhibitions', false, 26214400,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/webm', 'video/quicktime', 'audio/mpeg', 'audio/ogg', 'audio/mp4', 'audio/wav', 'model/gltf-binary'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "gallery files: read own" on storage.objects;
create policy "gallery files: read own" on storage.objects for select to authenticated using (bucket_id = 'exhibitions' and public.owns_exhibition(split_part(name, '/', 1)));
drop policy if exists "gallery files: read what is on show" on storage.objects;
create policy "gallery files: read what is on show" on storage.objects for select to anon, authenticated using (bucket_id = 'exhibitions' and public.file_is_on_show(name));
drop policy if exists "gallery files: add own" on storage.objects;
create policy "gallery files: add own" on storage.objects for insert to authenticated with check (
  bucket_id = 'exhibitions' and name ~ '^[0-9a-f-]{36}/[0-9a-f]{40}\.[a-z0-9]{2,4}$' and public.owns_exhibition(split_part(name, '/', 1)) and public.has_storage_left());
drop policy if exists "gallery files: delete own" on storage.objects;
create policy "gallery files: delete own" on storage.objects for delete to authenticated using (bucket_id = 'exhibitions' and public.owns_exhibition(split_part(name, '/', 1)));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('works', 'works', false, 26214400, array['image/jpeg', 'video/mp4', 'video/webm', 'video/quicktime', 'model/gltf-binary'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "work files: read own or sent to me" on storage.objects;
create policy "work files: read own or sent to me" on storage.objects for select to authenticated using (
  bucket_id = 'works' and (split_part(name, '/', 1) = (select auth.uid())::text or public.work_file_sent_to_me(name)));
drop policy if exists "work files: add own" on storage.objects;
create policy "work files: add own" on storage.objects for insert to authenticated with check (
  bucket_id = 'works' and name ~ '^[0-9a-f-]{36}/[0-9a-f]{40}\.[a-z0-9]{2,4}$' and split_part(name, '/', 1) = (select auth.uid())::text and public.has_storage_left());
drop policy if exists "work files: delete own" on storage.objects;
create policy "work files: delete own" on storage.objects for delete to authenticated using (bucket_id = 'works' and split_part(name, '/', 1) = (select auth.uid())::text);

-- ======== The weekly competition (compete.html). ========
-- A round has two weeks: artists enter works, then visitors and the jury vote. A new round starts every week, so while one is voted on, the next one takes works.
-- Nothing has to run in the background: the first visitor after a round ends makes the database count it and start the next one (competition_settle).

-- ---- Settings. The gallery owner changes most of them on compete.html, all of them can be changed in the Table Editor (table "competition"). ----
create table if not exists public.competition (
  id boolean primary key default true check (id),                                          -- there is only ever one row
  running boolean not null default false,                                                  -- false: no new rounds start, the ones that started are finished
  time_zone text not null default 'UTC',                                                   -- taken from the owner's browser when they press Start
  turn_day int not null default 1 check (turn_day between 1 and 7),                        -- the day on which rounds change at midnight, 1 = Monday
  winners int not null default 3 check (winners between 1 and 10),                         -- per round
  jury_share int not null default 50 check (jury_share between 0 and 100),                 -- percent of the points that come from the jury, the rest from visitors
  entries_each int not null default 1 check (entries_each between 1 and 10),               -- works per artist and round
  votes_each int not null default 3 check (votes_each between 1 and 20),                   -- votes per visitor and round, each for another work
  min_account_hours int not null default 24 check (min_account_hours between 0 and 720),   -- how old an account must be to vote
  hang_rounds int not null default 4 check (hang_rounds between 1 and 26)                  -- the winners of this many rounds hang in the main gallery
);
insert into public.competition default values on conflict do nothing;

-- Email services for throwaway addresses. Accounts with these addresses cannot vote. Add more in the Table Editor.
create table if not exists public.competition_blocked_mail (domain text primary key check (domain = lower(domain)));
insert into public.competition_blocked_mail (domain) values ('mailinator.com'), ('guerrillamail.com'), ('sharklasers.com'), ('10minutemail.com'), ('temp-mail.org'), ('tempmail.com'),
  ('yopmail.com'), ('trashmail.com'), ('getnada.com'), ('dispostable.com'), ('maildrop.cc'), ('throwawaymail.com'), ('fakeinbox.com'), ('mintemail.com'), ('mohmal.com') on conflict do nothing;

create table if not exists public.judges (
  user_id uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);
create table if not exists public.rounds (
  id int primary key,                                         -- round 1, 2, 3...
  enter_from timestamptz not null,
  vote_from timestamptz not null,
  ends_at timestamptz not null,
  closed boolean not null default false,                      -- true: the votes are counted
  winners int,                                                -- the three below are filled in when the votes are counted
  voters int,
  judges int,
  salt uuid not null default gen_random_uuid(),
  check (enter_from < vote_from and vote_from < ends_at)
);
create table if not exists public.entries (
  id uuid primary key default gen_random_uuid(),
  round_id int not null references public.rounds (id) on delete cascade,
  work_id uuid not null references public.works (id) on delete cascade,      -- an artist who deletes a work also takes it out of the competition
  removed boolean not null default false,                     -- taken out by the gallery owner
  created_at timestamptz not null default now(),
  votes int, jury numeric, points numeric, place int,         -- filled in when the votes are counted. jury: the average, 0 to 10
  unique (round_id, work_id)
);
create index if not exists entries_work on public.entries (work_id);
-- Who takes part in the vote of a round. One row per person, and one per mailbox.
create table if not exists public.ballots (
  round_id int not null references public.rounds (id) on delete cascade,
  voter uuid not null references auth.users (id) on delete cascade,
  mailbox text,                                               -- the email address without the parts that can be varied freely. Erased when the votes are counted
  network text,                                               -- a fingerprint of the internet address, to spot many accounts from one place. Erased when the votes are counted
  counted boolean not null default true,                      -- false: the gallery owner does not trust this account
  created_at timestamptz not null default now(),
  primary key (round_id, voter),
  unique (round_id, mailbox)
);
create table if not exists public.votes (
  entry_id uuid not null references public.entries (id) on delete cascade,
  round_id int not null,
  voter uuid not null,
  primary key (entry_id, voter),
  foreign key (round_id, voter) references public.ballots (round_id, voter) on delete cascade
);
create index if not exists votes_voter on public.votes (round_id, voter);
create table if not exists public.scores (
  entry_id uuid not null references public.entries (id) on delete cascade,
  judge uuid not null references auth.users (id) on delete cascade,
  score int not null check (score between 1 and 10),
  primary key (entry_id, judge)
);

-- No rules for any of these tables: only the functions below can read or change them.
alter table public.competition enable row level security;
alter table public.competition_blocked_mail enable row level security;
alter table public.judges enable row level security;
alter table public.rounds enable row level security;
alter table public.entries enable row level security;
alter table public.ballots enable row level security;
alter table public.votes enable row level security;
alter table public.scores enable row level security;
revoke all on public.competition, public.competition_blocked_mail, public.judges, public.rounds, public.entries, public.ballots, public.votes, public.scores from anon, authenticated;

-- ---- Rounds ----
-- The next change of rounds: midnight on the chosen day, at least three days away, so no week is too short
create or replace function public.competition_next_turn(p_from timestamptz) returns timestamptz language sql stable set search_path = '' as $$
  select min(d at time zone c.time_zone) from public.competition c, generate_series(date_trunc('day', p_from at time zone c.time_zone), date_trunc('day', p_from at time zone c.time_zone) + interval '11 days', interval '1 day') d
  where extract(isodow from d) = c.turn_day and d at time zone c.time_zone >= p_from + interval '3 days'
$$;
-- Counts a round. The best work of the visitors gets all their points and the others their part of it, and the same for the jury.
-- A judge who took part but gave a work no score counts as 0 for it. If only one side voted, that side decides alone.
create or replace function public.competition_count(p_round int) returns void language plpgsql set search_path = '' as $$
declare c public.competition;
begin
  select * into c from public.competition;
  with panel as (select distinct s.judge from public.scores s join public.entries e on e.id = s.entry_id join public.judges j on j.user_id = s.judge where e.round_id = p_round),
  raw as (select e.id, e.created_at,
      (select count(*) from public.votes v join public.ballots b on b.round_id = v.round_id and b.voter = v.voter
        where v.entry_id = e.id and b.counted and not exists (select 1 from public.judges j where j.user_id = v.voter)) as votes,
      coalesce((select sum(coalesce(s.score, 0))::numeric / count(*) from panel p left join public.scores s on s.entry_id = e.id and s.judge = p.judge where p.judge <> w.owner), 0) as jury
    from public.entries e join public.works w on w.id = e.work_id where e.round_id = p_round and not e.removed),
  best as (select max(votes)::numeric as votes, max(jury) as jury from raw),
  sums as (select r.*, round(case when b.votes = 0 and b.jury = 0 then 0 when b.jury = 0 then 100 * r.votes / b.votes when b.votes = 0 then 100 * r.jury / b.jury
      else c.jury_share * r.jury / b.jury + (100 - c.jury_share) * r.votes / b.votes end, 1) as points from raw r, best b),
  ranked as (select s.*, row_number() over (order by s.points desc, s.jury desc, s.votes desc, s.created_at, s.id) as place from sums s)
  update public.entries e set votes = r.votes, jury = round(r.jury, 1), points = r.points, place = case when r.points > 0 then r.place end from ranked r where r.id = e.id;
  update public.rounds r set closed = true, winners = c.winners,
    voters = (select count(distinct v.voter) from public.votes v join public.ballots b on b.round_id = v.round_id and b.voter = v.voter
      where v.round_id = p_round and b.counted and not exists (select 1 from public.judges j where j.user_id = v.voter)),
    judges = (select count(distinct s.judge) from public.scores s join public.entries e on e.id = s.entry_id join public.judges j on j.user_id = s.judge where e.round_id = p_round)
    where r.id = p_round;
  update public.ballots set mailbox = null, network = null where round_id = p_round;
end $$;
-- Brings the competition up to date. Every function that people can call starts with it.
create or replace function public.competition_settle() returns void language plpgsql set search_path = '' as $$
declare r record; go boolean := (select running from public.competition); turn timestamptz;
begin
  if not exists (select 1 from public.rounds where not closed and ends_at <= now()) and (not go or exists (select 1 from public.rounds where vote_from > now())) then return; end if;
  perform pg_advisory_xact_lock(hashtext('competition'));
  for r in select id from public.rounds where not closed and ends_at <= now() order by id loop perform public.competition_count(r.id); end loop;
  if go and not exists (select 1 from public.rounds where vote_from > now()) then
    turn := greatest(public.competition_next_turn(now()), (select max(ends_at) from public.rounds));            -- never two votes at the same time
    insert into public.rounds (id, enter_from, vote_from, ends_at) select coalesce(max(id), 0) + 1, now(), turn, public.competition_next_turn(turn) from public.rounds;
  end if;
end $$;

-- ---- Protection against fake accounts ----
-- name+anything@ is the same mailbox as name@, and Gmail ignores dots
create or replace function public.competition_mailbox(p_email text) returns text language sql immutable set search_path = '' as $$
  select case when d in ('gmail.com', 'googlemail.com') then replace(n, '.', '') || '@gmail.com' else n || '@' || d end
  from (select split_part(split_part(lower(p_email), '@', 1), '+', 1) as n, split_part(lower(p_email), '@', 2) as d) x
$$;
create or replace function public.competition_network(p_salt uuid) returns text language plpgsql stable set search_path = '' as $$
declare h json := nullif(current_setting('request.headers', true), '')::json; a text := coalesce(h ->> 'cf-connecting-ip', trim(split_part(h ->> 'x-forwarded-for', ',', 1)));
begin
  if coalesce(a, '') = '' then return null; end if;
  begin if family(a::inet) = 6 then a := network(set_masklen(a::inet, 64))::text; end if; exception when others then return null; end;          -- one home has a whole /64 of IPv6 addresses
  return left(encode(sha256(convert_to(p_salt::text || a, 'UTF8')), 'hex'), 24);
end $$;
-- Why this account cannot vote, or null when it can. "new" goes away by itself when the account is old enough.
create or replace function public.competition_vote_problem(p_round int) returns text language sql stable set search_path = '' as $$
  select case when u.id is null then 'login'
    when exists (select 1 from public.judges j where j.user_id = u.id) then 'judge'
    when u.email_confirmed_at is null or u.email is null then 'email'
    when exists (select 1 from public.competition_blocked_mail m where split_part(lower(u.email), '@', 2) = m.domain or split_part(lower(u.email), '@', 2) like '%.' || m.domain) then 'mail'
    when exists (select 1 from public.ballots b where b.round_id = p_round and b.voter <> u.id and b.mailbox = public.competition_mailbox(u.email)) then 'twin'
    when u.created_at > now() - make_interval(hours => c.min_account_hours) then 'new' end
  from public.competition c left join auth.users u on u.id = auth.uid()
$$;

-- ---- What people can do ----
create or replace function public.enter_competition(p_work uuid) returns void language plpgsql security definer set search_path = '' as $$
declare r public.rounds; w public.works;
begin
  perform public.competition_settle();
  select * into r from public.rounds where vote_from > now() order by id limit 1;
  if not found then raise exception 'The competition does not take works at the moment.'; end if;
  select * into w from public.works x where x.id = p_work and x.owner = auth.uid();
  if not found then raise exception 'This work was not found in your account.'; end if;
  if w.type not in ('', 'photo') then raise exception 'Only paintings, drawings, digital images and photographs can take part.'; end if;
  if not exists (select 1 from storage.objects o where o.bucket_id = 'works' and o.name = w.owner || '/' || w.file) then raise exception 'The picture of this work is missing. Upload it again.'; end if;
  if exists (select 1 from public.judges j where j.user_id = auth.uid()) then raise exception 'You are in the jury, so you cannot enter your own work.'; end if;
  if exists (select 1 from public.entries e join public.works x on x.id = e.work_id join public.rounds o on o.id = e.round_id where x.owner = w.owner and x.file = w.file and e.place <= o.winners) then raise exception 'This work has already won. Enter another one.'; end if;
  perform pg_advisory_xact_lock(hashtext(auth.uid()::text));             -- one at a time per person, so the limit below holds
  if exists (select 1 from public.entries e where e.round_id = r.id and e.work_id = p_work) then return; end if;
  if (select count(*) from public.entries e join public.works x on x.id = e.work_id where e.round_id = r.id and x.owner = auth.uid()) >= (select entries_each from public.competition) then
    raise exception 'You have entered as many works as one artist can in this round. Take one back first.';
  end if;
  insert into public.entries (round_id, work_id) values (r.id, p_work);
end $$;
create or replace function public.withdraw_entry(p_entry uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.entries e using public.rounds r where e.id = p_entry and r.id = e.round_id and r.vote_from > now() and not e.removed and public.owns_work(e.work_id);
  if not found then raise exception 'You can only take a work back before the voting starts.'; end if;
end $$;
create or replace function public.cast_vote(p_entry uuid, p_on boolean) returns void language plpgsql security definer set search_path = '' as $$
declare r public.rounds; artist uuid; c public.competition; me auth.users; problem text;
begin
  perform public.competition_settle();
  select * into c from public.competition;
  select w.owner into artist from public.entries e join public.works w on w.id = e.work_id where e.id = p_entry and not e.removed and not public.is_hidden('entry:' || e.work_id);
  select x.* into r from public.rounds x join public.entries e on e.round_id = x.id where e.id = p_entry and x.vote_from <= now() and x.ends_at > now();
  if artist is null or r.id is null then raise exception 'The voting on this work is over. Reload the page.'; end if;
  problem := public.competition_vote_problem(r.id);
  if problem is not null then raise exception '%', case problem when 'login' then 'Log in to vote.' when 'judge' then 'You are in the jury. Give the works a score instead.'
    when 'email' then 'Confirm your email address before you vote.' when 'mail' then 'Accounts with a throwaway email address cannot vote.' when 'twin' then 'Another account with your email address has already voted in this round.'
    else 'Your account is too new to vote. Try again later.' end; end if;
  if artist = auth.uid() then raise exception 'You cannot vote for your own work.'; end if;
  perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
  if not p_on then delete from public.votes v where v.entry_id = p_entry and v.voter = auth.uid(); return; end if;
  if exists (select 1 from public.votes v where v.entry_id = p_entry and v.voter = auth.uid()) then return; end if;
  if (select count(*) from public.votes v join public.entries e on e.id = v.entry_id where v.round_id = r.id and v.voter = auth.uid() and not e.removed and not public.is_hidden('entry:' || e.work_id)) >= c.votes_each then raise exception 'You have used all your votes. Take one back to vote for another work.'; end if;
  select * into me from auth.users u where u.id = auth.uid();
  begin
    insert into public.ballots (round_id, voter, mailbox, network) values (r.id, me.id, public.competition_mailbox(me.email), public.competition_network(r.salt)) on conflict (round_id, voter) do nothing;
  exception when unique_violation then raise exception 'Another account with your email address has already voted in this round.'; end;
  insert into public.votes (entry_id, round_id, voter) values (p_entry, r.id, me.id);
end $$;
create or replace function public.score_entry(p_entry uuid, p_score int) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.competition_settle();
  if not exists (select 1 from public.judges j where j.user_id = auth.uid()) then raise exception 'Only the jury can give scores.'; end if;
  if not exists (select 1 from public.entries e join public.rounds r on r.id = e.round_id where e.id = p_entry and not e.removed and not public.is_hidden('entry:' || e.work_id) and r.vote_from <= now() and r.ends_at > now()) then raise exception 'The voting on this work is over. Reload the page.'; end if;
  if exists (select 1 from public.entries e where e.id = p_entry and public.owns_work(e.work_id)) then raise exception 'You cannot score your own work.'; end if;
  if p_score is null then delete from public.scores s where s.entry_id = p_entry and s.judge = auth.uid(); return; end if;
  insert into public.scores (entry_id, judge, score) values (p_entry, auth.uid(), p_score) on conflict (entry_id, judge) do update set score = excluded.score;
end $$;

-- ---- What people can see. Votes are secret until they are counted, and only winners see their place in public. ----
create or replace function public.competition_file_is_on_show(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.works w join public.entries e on e.work_id = w.id join public.rounds r on r.id = e.round_id
    where w.owner::text = split_part(p_name, '/', 1) and w.file = split_part(p_name, '/', 2) and not e.removed
      and ((not public.is_hidden('entry:' || e.work_id) and ((r.vote_from <= now() and r.ends_at > now()) or (r.closed and e.place <= r.winners))) or public.publishing_status() = 'owner'))
$$;
create or replace function public.competition_state() returns json language plpgsql security definer set search_path = '' as $$
declare c public.competition; entering public.rounds; voting public.rounds; judge boolean;
begin
  perform public.competition_settle();
  select * into c from public.competition;
  select * into entering from public.rounds where vote_from > now() order by id limit 1;
  select * into voting from public.rounds where vote_from <= now() and ends_at > now() order by id limit 1;
  judge := exists (select 1 from public.judges j where j.user_id = auth.uid());
  return json_build_object('running', c.running, 'winners', c.winners, 'jury_share', c.jury_share, 'entries_each', c.entries_each, 'votes_each', c.votes_each, 'min_account_hours', c.min_account_hours, 'hang_rounds', c.hang_rounds,
    'owner', public.publishing_status() = 'owner', 'judge', judge, 'has_jury', exists (select 1 from public.judges),
    'entering', case when entering.id is not null then json_build_object('round', entering.id, 'until', entering.vote_from, 'count', (select count(*) from public.entries e where e.round_id = entering.id and not e.removed)) end,
    'voting', case when voting.id is not null then json_build_object('round', voting.id, 'until', voting.ends_at, 'problem', public.competition_vote_problem(voting.id),
      'can_vote_from', (select u.created_at + make_interval(hours => c.min_account_hours) from auth.users u where u.id = auth.uid()),
      'works', (select coalesce(json_agg(json_build_object('id', e.id, 'title', w.title, 'artist', w.artist, 'year', w.year, 'medium', w.medium, 'about', w.about, 'file', w.owner || '/' || w.file, 'mine', w.owner = auth.uid(),
          'voted', exists (select 1 from public.votes v where v.entry_id = e.id and v.voter = auth.uid()), 'score', (select s.score from public.scores s where s.entry_id = e.id and s.judge = auth.uid()))
          order by md5(e.id::text || coalesce(auth.uid()::text, current_date::text))), '[]')               -- everyone gets another order, so no work is always first
        from public.entries e join public.works w on w.id = e.work_id where e.round_id = voting.id and not e.removed and not public.is_hidden('entry:' || e.work_id))) end,
    'mine', (select coalesce(json_agg(json_build_object('id', e.id, 'work_id', e.work_id, 'title', w.title, 'round', r.id, 'removed', e.removed, 'state', case when r.closed then 'done' when r.vote_from > now() then 'entered' else 'voting' end,
        'votes', e.votes, 'jury', e.jury, 'points', e.points, 'place', e.place, 'won', coalesce(e.place <= r.winners, false)) order by r.id desc, e.created_at), '[]')
      from public.entries e join public.works w on w.id = e.work_id join public.rounds r on r.id = e.round_id where w.owner = auth.uid()),
    'results', (select coalesce(json_agg(json_build_object('round', r.id, 'ended', r.ends_at, 'voters', r.voters, 'judges', r.judges, 'works', (select coalesce(json_agg(json_build_object('id', e.id, 'title', w.title, 'artist', w.artist, 'year', w.year, 'medium', w.medium,
          'file', w.owner || '/' || w.file, 'votes', e.votes, 'jury', e.jury, 'points', e.points, 'place', e.place) order by e.place), '[]')
        from public.entries e join public.works w on w.id = e.work_id where e.round_id = r.id and not e.removed and not public.is_hidden('entry:' || e.work_id) and e.place <= r.winners)) order by r.id desc), '[]')
      from (select * from public.rounds where closed order by id desc limit 10) r));
end $$;
-- One line for the home screen
create or replace function public.competition_now() returns json language plpgsql security definer set search_path = '' as $$
begin
  perform public.competition_settle();
  return (select json_build_object('running', c.running, 'enter_until', (select min(r.vote_from) from public.rounds r where r.vote_from > now()),
    'vote_until', (select min(r.ends_at) from public.rounds r where r.vote_from <= now() and r.ends_at > now()),
    'works', (select count(*) from public.entries e join public.rounds r on r.id = e.round_id where r.vote_from <= now() and r.ends_at > now() and not e.removed and not public.is_hidden('entry:' || e.work_id)),
    'has_results', exists (select 1 from public.rounds r where r.closed)) from public.competition c);
end $$;
-- The works that hang in the main gallery, newest winners first. main: the link name of the main gallery, empty when it is this website's own exhibition
create or replace function public.competition_winners() returns json language plpgsql security definer set search_path = '' as $$
begin
  perform public.competition_settle();
  return json_build_object('main', (select p.slug from public.publications p join public.exhibitions e on e.id = p.exhibition_id where p.is_main and not p.private and public.is_open(p.opens_at, p.closes_at) and public.may_publish(e.owner) and not public.is_hidden('gallery:' || p.exhibition_id)),
    'works', (select coalesce(json_agg(json_build_object('round', x.round_id, 'ended', x.ends_at, 'place', x.place, 'type', x.type, 'title', x.title, 'artist', x.artist, 'year', x.year, 'medium', x.medium, 'about', x.about, 'price', x.price, 'contact', x.contact,
        'height', x.height, 'file', x.owner || '/' || x.file) order by x.round_id desc, x.place), '[]')
      from (select e.round_id, e.place, r.ends_at, w.* from public.entries e join public.works w on w.id = e.work_id
        join (select * from public.rounds o where o.closed and exists (select 1 from public.entries y where y.round_id = o.id and not y.removed and y.place <= o.winners) order by o.id desc limit (select hang_rounds from public.competition)) r on r.id = e.round_id
        where not e.removed and not public.is_hidden('entry:' || e.work_id) and e.place <= r.winners order by e.round_id desc, e.place limit 24) x));
end $$;

-- ---- For the gallery owner ----
create or replace function public.competition_admin() returns json language plpgsql security definer set search_path = '' as $$
declare voting int;
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  perform public.competition_settle();
  select r.id into voting from public.rounds r where r.vote_from <= now() and r.ends_at > now() order by r.id limit 1;
  return json_build_object('settings', (select row_to_json(c) from public.competition c),
    'judges', (select coalesce(json_agg(json_build_object('id', u.id, 'email', u.email, 'scored', (select count(*) from public.scores s join public.entries e on e.id = s.entry_id where s.judge = u.id and e.round_id = voting and not e.removed)) order by j.added_at), '[]')
      from public.judges j join auth.users u on u.id = j.user_id),
    'entries', (select coalesce(json_agg(json_build_object('id', e.id, 'round', e.round_id, 'title', w.title, 'artist', w.artist, 'email', u.email, 'file', w.owner || '/' || w.file, 'removed', e.removed, 'state', case when r.closed then 'won' when r.vote_from > now() then 'entered' else 'voting' end) order by e.round_id desc, e.created_at), '[]')
      from public.entries e join public.works w on w.id = e.work_id join auth.users u on u.id = w.owner join public.rounds r on r.id = e.round_id
      where not r.closed or (not e.removed and e.place <= r.winners and r.id in (select o.id from public.rounds o where o.closed order by o.id desc limit 10))),
    'voters', (select coalesce(json_agg(json_build_object('id', b.voter, 'email', u.email, 'joined', u.created_at, 'counted', b.counted,
        'same_network', (select count(*) from public.ballots o where o.round_id = b.round_id and o.network = b.network)) order by (select count(*) from public.ballots o where o.round_id = b.round_id and o.network = b.network) desc, b.network, u.created_at desc), '[]')
      from public.ballots b join auth.users u on u.id = b.voter where b.round_id = voting and exists (select 1 from public.votes v where v.round_id = b.round_id and v.voter = b.voter)));
end $$;
-- Settings that are left out keep what they were. They count for the next result, dates that are already set do not move.
create or replace function public.set_competition(p_running boolean default null, p_time_zone text default null, p_turn_day int default null, p_winners int default null, p_jury_share int default null,
  p_entries_each int default null, p_votes_each int default null, p_min_account_hours int default null, p_hang_rounds int default null) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  perform public.competition_settle();
  if p_time_zone is not null and not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = p_time_zone) then p_time_zone := null; end if;
  update public.competition c set running = coalesce(p_running, c.running), time_zone = coalesce(p_time_zone, c.time_zone), turn_day = coalesce(p_turn_day, c.turn_day), winners = coalesce(p_winners, c.winners),
    jury_share = coalesce(p_jury_share, c.jury_share), entries_each = coalesce(p_entries_each, c.entries_each), votes_each = coalesce(p_votes_each, c.votes_each),
    min_account_hours = coalesce(p_min_account_hours, c.min_account_hours), hang_rounds = coalesce(p_hang_rounds, c.hang_rounds) where c.id;
  perform public.competition_settle();
end $$;
create or replace function public.set_judge(p_email text, p_on boolean) returns void language plpgsql security definer set search_path = '' as $$
declare who uuid;
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  perform public.competition_settle();
  select u.id into who from auth.users u where lower(u.email) = lower(trim(p_email)) and u.email_confirmed_at is not null order by u.created_at limit 1;
  if who is null then raise exception 'There is no account with this email address yet. Ask this person to log in once, then add them.'; end if;
  if p_on then insert into public.judges (user_id) values (who) on conflict do nothing; else delete from public.judges j where j.user_id = who; end if;
end $$;
-- Takes a work out, also a winner: the works behind it then move up. Before the votes are counted it can be put back.
create or replace function public.remove_entry(p_entry uuid, p_removed boolean) returns void language plpgsql security definer set search_path = '' as $$
declare e public.entries; r public.rounds;
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  perform public.competition_settle();
  select * into e from public.entries x where x.id = p_entry for update;
  select * into r from public.rounds x where x.id = e.round_id;
  if e.id is null or e.removed = p_removed then return; end if;
  if r.closed and not p_removed then raise exception 'The votes of this round are already counted, so the work cannot be put back.'; end if;
  update public.entries x set removed = p_removed, place = null where x.id = p_entry;
  if r.closed then update public.entries x set place = x.place - 1 where x.round_id = r.id and x.place > e.place; end if;
end $$;
create or replace function public.set_voter(p_voter uuid, p_counted boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  perform public.competition_settle();
  update public.ballots b set counted = p_counted from public.rounds r where r.id = b.round_id and b.voter = p_voter and not r.closed;
end $$;

revoke execute on function public.competition_next_turn(timestamptz), public.competition_count(int), public.competition_settle(), public.competition_mailbox(text), public.competition_network(uuid), public.competition_vote_problem(int),
  public.enter_competition(uuid), public.withdraw_entry(uuid), public.cast_vote(uuid, boolean), public.score_entry(uuid, int), public.competition_file_is_on_show(text), public.competition_state(), public.competition_now(), public.competition_winners(),
  public.competition_admin(), public.set_competition(boolean, text, int, int, int, int, int, int, int), public.set_judge(text, boolean), public.remove_entry(uuid, boolean), public.set_voter(uuid, boolean) from public, anon, authenticated;
grant execute on function public.enter_competition(uuid), public.withdraw_entry(uuid), public.cast_vote(uuid, boolean), public.score_entry(uuid, int),
  public.competition_admin(), public.set_competition(boolean, text, int, int, int, int, int, int, int), public.set_judge(text, boolean), public.remove_entry(uuid, boolean), public.set_voter(uuid, boolean) to authenticated;
grant execute on function public.competition_file_is_on_show(text), public.competition_state(), public.competition_now(), public.competition_winners() to anon, authenticated;

drop policy if exists "work files: read what is in the competition" on storage.objects;
create policy "work files: read what is in the competition" on storage.objects for select to anon, authenticated using (bucket_id = 'works' and public.competition_file_is_on_show(name));

-- ======== Gallery sizes (my.html). The tables and the checks are further up: plans, plan_of, plan_problem and publish_exhibition. ========
-- Everything the pages show about sizes. Prices are only in it for the gallery owner.
create or replace function public.gallery_plans() returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('max_exhibitions', public.my_max_exhibitions(), 'max_bytes', public.my_max_bytes(),
    'mine', case when not (select anyone_can_publish from public.limits) then (public.plan_of(auth.uid())).id end,
    'until', (select p.plan_until from public.publishers p where p.user_id = auth.uid() and p.approved),        -- also when it has passed
    'asked', (select p.asked_plan from public.publishers p where p.user_id = auth.uid()),
    'plans', (select json_agg(json_strip_nulls(json_build_object('id', l.id, 'name', l.name, 'galleries', l.galleries, 'rooms', l.rooms, 'floor_m2', l.floor_m2, 'works', l.works,
        'exhibitions', l.exhibitions, 'megabytes', l.megabytes, 'price', case when o.yes then l.price end, 'currency', case when o.yes then l.currency end)) order by l.place, l.id)
      from public.plans l, (select public.publishing_status() = 'owner' as yes) o))
$$;
-- p_plans: a list like the one above. Published galleries stay as they are, new limits count from the next time someone publishes.
create or replace function public.set_plans(p_plans json) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  update public.plans l set name = trim(n.name), galleries = n.galleries, rooms = n.rooms, floor_m2 = n.floor_m2, works = n.works, exhibitions = n.exhibitions, megabytes = n.megabytes, price = n.price
    from json_to_recordset(p_plans) as n(id text, name text, galleries int, rooms int, floor_m2 int, works int, exhibitions int, megabytes int, price numeric) where n.id = l.id;
end $$;
revoke execute on function public.gallery_plans(), public.set_plans(json) from public, anon, authenticated;
grant execute on function public.gallery_plans(), public.set_plans(json) to authenticated;

-- ======== Reports (report.html for visitors, reports.html for the gallery owner). The tables and is_hidden are further up. ========
-- p_kind 'gallery', 'work' or 'comment' belongs to the gallery with the link name p_slug. p_work is the path of the work's file as it is in the exhibition, p_title its title.
-- For p_kind 'comment' and 'talk', p_comment is the id of the message or the talk.
-- For p_kind 'entry', p_work is the picture of a work in the weekly competition, as competition_state gives it.
create or replace function public.report_problem(p_kind text, p_reason text, p_details text default '', p_contact text default '', p_slug text default null, p_work text default null, p_title text default null, p_comment uuid default null)
returns json language plpgsql security definer set search_path = '' as $$
declare p public.publications; c public.comments; l public.talks; w public.works; s public.report_settings; r public.reports; key text; fingerprint text; hour timestamptz := now() - interval '1 hour';
begin
  r.reason := p_reason; r.details := trim(coalesce(p_details, '')); r.contact := trim(coalesce(p_contact, ''));
  if r.reason is null or r.reason not in ('copyright', 'privacy', 'hate', 'adult', 'illegal', 'spam', 'other') then raise exception 'Choose what is wrong.'; end if;
  if char_length(r.details) > 2000 or char_length(r.contact) > 200 then raise exception 'The description can have 2000 characters and the contact 200.'; end if;
  if r.details = '' and r.reason in ('copyright', 'other') then raise exception 'Describe the problem.'; end if;
  if r.contact = '' and r.reason = 'copyright' then raise exception 'Add an email address, so the gallery can ask you about your rights.'; end if;
  if p_kind = 'entry' then
    select x.* into w from public.works x join public.entries e on e.work_id = x.id where x.owner || '/' || x.file = p_work and public.competition_file_is_on_show(p_work) order by e.round_id desc limit 1;
    if w.id is null then raise exception 'This work is not on show any more.'; end if;
    r.target := 'entry:' || w.id; r.work_id := w.id; r.title := w.title;
  else
    if p_kind = 'comment' then
      select x.* into c from public.comments x where x.id = p_comment and not public.is_hidden('comment:' || x.id);
      select x.* into p from public.publications x where x.exhibition_id = c.exhibition_id and (x.private or not c.private);
    elsif p_kind = 'talk' then
      select x.* into l from public.talks x where x.id = p_comment and not public.is_hidden('talk:' || x.id);
      select x.* into p from public.publications x where x.exhibition_id = l.exhibition_id;
    else select x.* into p from public.publications x where x.slug = p_slug; end if;
    if p.exhibition_id is null or not public.can_see_gallery(p.exhibition_id) then raise exception 'This is not on show any more.'; end if;
    r.exhibition_id := p.exhibition_id;
    if p_kind = 'comment' then r.target := 'comment:' || c.id; r.comment_id := c.id; r.title := c.name || ': ' || c.body;
    elsif p_kind = 'talk' then r.target := 'talk:' || l.id; r.title := l.title || ', with ' || l.speaker || case when l.about <> '' then E'\n' || l.about else '' end;
    elsif p_kind = 'gallery' then r.target := 'gallery:' || p.exhibition_id; r.title := p.title;
    elsif p_kind = 'work' and json_typeof(p.data -> 'art') = 'array' then
      select public.work_key(a, p.files), left(coalesce(nullif(a ->> 'title', ''), 'Untitled'), 300) into key, r.title from json_array_elements(public.shown_data(p) -> 'art') a
        where coalesce(a ->> 'title', '') = coalesce(p_title, '') and coalesce(case a ->> 'type' when 'video' then a ->> 'video' when 'sculpture' then a ->> 'model' else a ->> 'img' end, '') = coalesce(p_work, '') limit 1;
      if key is null then raise exception 'This work is not on show any more.'; end if;
      r.target := 'work:' || p.exhibition_id || '/' || key;
    else raise exception 'Choose what you want to report.'; end if;
  end if;
  perform pg_advisory_xact_lock(hashtext('reports'));                     -- one at a time, so the limits below hold
  select * into s from public.report_settings;
  update public.reports x set network = null where x.network is not null and x.created_at < now() - interval '1 day';
  if auth.uid() is not null then
    if exists (select 1 from public.reports x where x.target = r.target and x.reporter = auth.uid() and x.state = 'open') then raise exception 'You have already reported this. The gallery will look at it.'; end if;
    if (select count(*) from public.reports x where x.reporter = auth.uid() and x.created_at > hour) >= s.per_account then raise exception 'You have sent a lot of reports in the last hour. Try again later.'; end if;
  else
    fingerprint := public.competition_network(s.salt);
    if (select count(*) from public.reports x where x.network = fingerprint and x.created_at > hour) >= s.per_network
      or (select count(*) from public.reports x where x.reporter is null and x.created_at > hour) >= s.without_account then raise exception 'There were a lot of reports in the last hour. Try again later, or log in first.'; end if;
  end if;
  insert into public.reports (target, exhibition_id, comment_id, work_id, title, reason, details, contact, reporter, network)
    values (r.target, r.exhibition_id, r.comment_id, r.work_id, r.title, r.reason, r.details, r.contact, auth.uid(), fingerprint);
  return 'true';
end $$;

-- ---- For the gallery owner ----
create or replace function public.count_reports() returns bigint language sql stable security definer set search_path = '' as $$
  select count(distinct r.target) from public.reports r where r.state = 'open' and public.publishing_status() = 'owner'
$$;
-- One item for everything that was reported or is hidden, with all its reports
create or replace function public.list_reports() returns json language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  update public.reports r set network = null where r.network is not null and r.created_at < now() - interval '1 day';
  delete from public.reports r where r.closed_at < now() - make_interval(days => (select keep_days from public.report_settings)) and not public.is_hidden(r.target);
  delete from public.hidden h where h.undone_at < now() - make_interval(days => (select keep_days from public.report_settings));
  return (with items as (
    select t.target, (array_agg(t.exhibition_id))[1] as exhibition_id, (array_agg(t.comment_id))[1] as comment_id, (array_agg(t.work_id))[1] as work_id,
      (array_agg(t.title order by t.created_at desc))[1] as title, max(t.created_at) as latest, count(*) filter (where t.state = 'open') as open
    from (select r.target, r.exhibition_id, r.comment_id, r.work_id, r.title, r.created_at, r.state from public.reports r
      union all select h.target, h.exhibition_id, h.comment_id, h.work_id, h.title, h.created_at, 'hidden' from public.hidden h where h.undone_at is null) t
    group by t.target order by (count(*) filter (where t.state = 'open') > 0) desc, public.is_hidden(t.target) desc, max(t.created_at) desc limit 200)
  select coalesce(json_agg(json_build_object('target', i.target, 'kind', split_part(i.target, ':', 1), 'title', i.title, 'open', i.open,
    'owner', (select u.email from auth.users u where u.id = coalesce(c.author, w.owner, e.owner)),
    'gallery', case when e.id is not null then json_build_object('title', coalesce(p.title, e.title), 'slug', p.slug, 'private', coalesce(p.private, false)) end,
    'file', case when i.work_id is not null then w.owner || '/' || w.file when i.target like 'work:%' and i.target not like '%/t-%' then substr(i.target, 6) end,
    'on_show', case when i.work_id is not null then public.competition_file_is_on_show(w.owner || '/' || w.file)
      when p.exhibition_id is null or not public.may_publish(e.owner) or not public.is_open(p.opens_at, p.closes_at) then false
      when i.target not like 'work:%' then true
      when i.target like '%/t-%' then exists (select 1 from json_array_elements(case when json_typeof(p.data -> 'art') = 'array' then p.data -> 'art' else '[]' end) a where public.work_key(a, p.files) = split_part(i.target, '/', 2))
      else exists (select 1 from jsonb_each_text(p.files) f where f.value = split_part(i.target, '/', 2)) end,
    'hidden', (select json_build_object('since', h.created_at, 'note', h.note, 'cover', h.cover is not null) from public.hidden h where h.target = i.target and h.undone_at is null),
    'reports', (select coalesce(json_agg(json_build_object('reason', r.reason, 'details', r.details, 'contact', r.contact, 'account', u.email, 'created_at', r.created_at, 'state', r.state) order by r.created_at desc), '[]')
      from public.reports r left join auth.users u on u.id = r.reporter where r.target = i.target))
    order by i.open > 0 desc, public.is_hidden(i.target) desc, i.latest desc), '[]')
  from items i left join public.comments c on c.id = i.comment_id left join public.works w on w.id = i.work_id left join public.exhibitions e on e.id = i.exhibition_id left join public.publications p on p.exhibition_id = i.exhibition_id);
end $$;
-- p_hide true: hides it. False: leaves it on show, or shows it again. Either way its reports are finished.
create or replace function public.moderate(p_target text, p_hide boolean, p_note text default '') returns void language plpgsql security definer set search_path = '' as $$
declare k record; stored text; picture text;
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  select x.* into k from (select r.exhibition_id, r.comment_id, r.work_id, r.title, r.created_at from public.reports r where r.target = p_target
    union all select h.exhibition_id, h.comment_id, h.work_id, h.title, h.created_at from public.hidden h where h.target = p_target) x order by x.created_at desc limit 1;
  if not found then raise exception 'This was deleted in the meantime.'; end if;
  if p_hide then
    if p_target like 'work:%' then
      stored := split_part(p_target, '/', 2);
      if stored ~ '\.(jpe?g|png|webp|gif)$' then select p.cover into picture from public.publications p where p.exhibition_id = k.exhibition_id; end if;
    end if;
    insert into public.hidden (target, exhibition_id, comment_id, work_id, title, file, cover, note) values (p_target, k.exhibition_id, k.comment_id, k.work_id, k.title, stored, picture, trim(coalesce(p_note, '')))
      on conflict (target) where undone_at is null do update set note = excluded.note;
  else update public.hidden h set undone_at = now() where h.target = p_target and h.undone_at is null; end if;
  update public.reports r set state = case when p_hide then 'hidden' else 'kept' end, closed_at = now() where r.target = p_target and (r.state = 'open' or (not p_hide and r.state = 'hidden'));
end $$;
-- What is hidden of the person who asks. They never learn who reported it.
create or replace function public.my_hidden() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(json_build_object('kind', split_part(h.target, ':', 1), 'exhibition_id', h.exhibition_id, 'work_id', h.work_id, 'title', h.title, 'file', h.file, 'cover', h.cover, 'note', h.note, 'since', h.created_at) order by h.created_at), '[]')
  from public.hidden h where h.undone_at is null and h.comment_id is null and (public.owns_exhibition(h.exhibition_id::text) or public.owns_work(h.work_id))
$$;
create or replace function public.can_review_file(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.publications p where p.exhibition_id::text = split_part(p_name, '/', 1) and public.can_review(p.exhibition_id)
    and (p.cover = split_part(p_name, '/', 2) or exists (select 1 from jsonb_each_text(p.files) f where f.value = split_part(p_name, '/', 2))))
$$;
revoke execute on function public.report_problem(text, text, text, text, text, text, text, uuid), public.count_reports(), public.list_reports(), public.moderate(text, boolean, text), public.my_hidden(), public.can_review_file(text) from public, anon, authenticated;
grant execute on function public.report_problem(text, text, text, text, text, text, text, uuid) to anon, authenticated;
grant execute on function public.count_reports(), public.list_reports(), public.moderate(text, boolean, text), public.my_hidden(), public.can_review_file(text) to authenticated;
drop policy if exists "gallery files: look at what was reported" on storage.objects;
create policy "gallery files: look at what was reported" on storage.objects for select to authenticated using (bucket_id = 'exhibitions' and public.can_review_file(name));

-- ======== Talks (gallery.html, my.html). A gallery's maker plans a talk, and visitors hear the speaker live. ========
-- The sound goes straight from the speaker's browser to each listener and is never stored. The database only keeps the plan, and
-- passes on the two short connection notes with which the browsers of a speaker and a listener find each other.
-- The tables are further up: talks and talk_knocks.
create or replace function public.talk_is_live(t public.talks) returns boolean language sql stable set search_path = '' as $$
  select coalesce(t.run is not null and t.live_seen > now() - interval '75 seconds', false)
$$;
create or replace function public.may_speak(t public.talks) returns boolean language sql stable security definer set search_path = '' as $$
  select public.can_see_gallery(t.exhibition_id) and not public.is_hidden('talk:' || t.id) and (public.owns_exhibition(t.exhibition_id::text)
    or exists (select 1 from auth.users u where u.id = auth.uid() and u.email_confirmed_at is not null and lower(u.email) = t.speaker_email))
$$;
-- The talks of a gallery that are still to come or going on. One that the gallery owner has hidden (see the reports above) is only in it for the gallery's maker, and so is the speaker's email address.
create or replace function public.gallery_talks(p_id uuid) returns json language sql stable security definer set search_path = '' as $$
  select case when public.can_see_gallery(p_id) or o.yes then json_build_object('now', now(), 'talks', (
    select coalesce(json_agg(json_build_object('id', t.id, 'title', t.title, 'speaker', t.speaker, 'about', t.about, 'starts_at', t.starts_at, 'minutes', t.minutes,
      'live', public.talk_is_live(t), 'may_speak', public.may_speak(t), 'hidden', public.is_hidden('talk:' || t.id), 'speaker_email', case when o.yes then t.speaker_email end) order by t.starts_at, t.id), '[]')
    from public.talks t where t.exhibition_id = p_id and (o.yes or not public.is_hidden('talk:' || t.id)) and (public.talk_is_live(t) or t.starts_at + make_interval(mins => t.minutes) > now() - interval '30 minutes' and (t.ended_at is null or public.may_speak(t))))) end
  from (select public.owns_exhibition(p_id::text) as yes) o
$$;
-- The next talks in public galleries, for the home screen
create or replace function public.next_talks() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(json_build_object('title', x.title, 'speaker', x.speaker, 'starts_at', x.starts_at, 'live', x.live, 'gallery', x.gallery, 'slug', x.slug) order by x.live desc, x.starts_at), '[]') from (
    select t.title, t.speaker, t.starts_at, public.talk_is_live(t) as live, p.title as gallery, p.slug from public.talks t join public.publications p on p.exhibition_id = t.exhibition_id
    where not p.private and t.starts_at between now() - interval '7 hours' and now() + interval '14 days'
      and (public.talk_is_live(t) or t.ended_at is null and t.starts_at > now() - interval '15 minutes') and public.can_see_gallery(t.exhibition_id) and not public.is_hidden('talk:' || t.id)
    order by 4 desc, t.starts_at limit 3) x
$$;

-- ---- Planning ----
create or replace function public.save_talk(p_exhibition uuid, p_talk uuid, p_title text, p_speaker text, p_starts timestamptz, p_minutes int, p_about text default '', p_email text default null) returns json language plpgsql security definer set search_path = '' as $$
declare mail text := nullif(lower(trim(p_email)), '');
begin
  if not public.owns_exhibition(p_exhibition::text) then raise exception 'This exhibition was not found in your account.'; end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_speaker), '') = '' or p_starts is null then raise exception 'Fill in a title, a speaker and a time.'; end if;
  if p_starts < now() - interval '1 hour' or p_starts > now() + interval '1 year' then raise exception 'Choose a time in the coming year.'; end if;
  if mail is not null and mail !~ '^[^@[:space:]]+@[^@[:space:]]+$' then raise exception 'The email address of the speaker is not complete.'; end if;
  if mail is not null and exists (select 1 from public.publications p where p.exhibition_id = p_exhibition and p.private) and not exists (select 1 from public.guests g where g.exhibition_id = p_exhibition and g.email = mail)
    and not exists (select 1 from auth.users u where u.id = auth.uid() and lower(u.email) = mail) then raise exception 'This gallery is private. Invite the speaker''s email address under "Publish settings" first.'; end if;
  perform pg_advisory_xact_lock(hashtext(auth.uid()::text));
  if p_talk is null then
    if (select count(*) from public.talks t where t.exhibition_id = p_exhibition and t.starts_at > now()) >= 20 then raise exception 'A gallery can have 20 planned talks. Delete one first.'; end if;
    insert into public.talks (exhibition_id, title, speaker, speaker_email, about, starts_at, minutes) values (p_exhibition, trim(p_title), trim(p_speaker), mail, coalesce(trim(p_about), ''), p_starts, p_minutes);
  else
    update public.talks t set title = trim(p_title), speaker = trim(p_speaker), speaker_email = mail, about = coalesce(trim(p_about), ''), starts_at = p_starts, minutes = p_minutes,
      ended_at = case when t.starts_at = p_starts then t.ended_at end where t.id = p_talk and t.exhibition_id = p_exhibition;
    if not found then raise exception 'This talk does not exist any more.'; end if;
  end if;
  return 'true';
end $$;
create or replace function public.remove_talk(p_talk uuid) returns json language plpgsql security definer set search_path = '' as $$
begin
  delete from public.talks t where t.id = p_talk and public.owns_exhibition(t.exhibition_id::text);
  if not found then return 'false'; end if;
  delete from public.reports r where r.target = 'talk:' || p_talk;       -- something that is deleted takes its reports with it
  delete from public.hidden h where h.target = 'talk:' || p_talk;
  return 'true';
end $$;

-- ---- Speaking. The answer of start_talk is a secret that only the speaking tab knows. ----
create or replace function public.start_talk(p_talk uuid) returns uuid language plpgsql security definer set search_path = '' as $$
declare t public.talks; fresh uuid := gen_random_uuid();
begin
  select * into t from public.talks x where x.id = p_talk;
  if t.id is null or not public.may_speak(t) then raise exception 'You cannot speak at this talk.'; end if;
  perform pg_advisory_xact_lock(hashtext(t.exhibition_id::text));       -- one speaker at a time in a gallery
  if t.starts_at > now() + interval '30 minutes' then raise exception 'You can start this talk from half an hour before its time.'; end if;
  if t.starts_at + make_interval(mins => t.minutes) < now() - interval '30 minutes' then raise exception 'The time of this talk is over. Plan a new one.'; end if;
  if exists (select 1 from public.talks x where x.exhibition_id = t.exhibition_id and public.talk_is_live(x) and x.live_by is distinct from auth.uid()) then raise exception 'Someone else is speaking in this gallery right now.'; end if;
  update public.talks x set run = null, live_seen = null where x.exhibition_id = t.exhibition_id and x.run is not null;
  delete from public.talk_knocks k where k.talk_id = p_talk or k.created_at < now() - interval '1 minute';
  update public.talks x set run = fresh, live_by = auth.uid(), live_seen = now(), ended_at = null where x.id = p_talk;
  return fresh;
end $$;
-- The speaking tab asks every few seconds who wants to listen. Nothing comes back when the talk was ended, deleted, or taken over by another tab.
create or replace function public.talk_door(p_run uuid) returns json language plpgsql security definer set search_path = '' as $$
declare t public.talks;
begin
  select * into t from public.talks x where x.run = p_run and x.live_by = auth.uid();
  if t.id is null or not public.may_speak(t) or t.starts_at + make_interval(mins => t.minutes) < now() - interval '2 hours' then return null; end if;
  if t.live_seen < now() - interval '15 seconds' then
    update public.talks x set live_seen = now() where x.id = t.id;
    delete from public.talk_knocks k where k.created_at < now() - interval '1 minute';
  end if;
  return (select coalesce(json_agg(json_build_object('id', k.id, 'offer', k.offer) order by k.created_at), '[]')
    from (select * from public.talk_knocks n where n.run = p_run and n.answer is null and n.created_at > now() - interval '30 seconds' order by n.created_at limit 12) k);
end $$;
create or replace function public.answer_knock(p_run uuid, p_knock uuid, p_answer text) returns json language plpgsql security definer set search_path = '' as $$
begin
  update public.talk_knocks k set answer = p_answer, offer = '' where k.id = p_knock and k.run = p_run and exists (select 1 from public.talks t where t.run = p_run and t.live_by = auth.uid());
  return to_json(found);
end $$;
create or replace function public.end_talk(p_run uuid) returns json language plpgsql security definer set search_path = '' as $$
begin
  update public.talks t set run = null, live_seen = null, ended_at = now() where t.run = p_run and t.live_by = auth.uid();
  if found then delete from public.talk_knocks k where k.run = p_run; return 'true'; end if;
  return 'false';
end $$;

-- ---- Listening ----
create or replace function public.knock(p_talk uuid, p_offer text) returns uuid language plpgsql security definer set search_path = '' as $$
declare t public.talks; net text; made uuid;
begin
  select * into t from public.talks x where x.id = p_talk;
  if t.id is null or not public.talk_is_live(t) or not public.can_see_gallery(t.exhibition_id) or public.is_hidden('talk:' || t.id) then raise exception 'This talk is not on right now.'; end if;
  if coalesce(p_offer, '') = '' or char_length(p_offer) > 12000 then raise exception 'This browser could not connect.'; end if;
  net := public.competition_network(t.run);
  if (select count(*) from public.talk_knocks k where k.run = t.run and k.answer is null and k.created_at > now() - interval '30 seconds') >= 80
    or (net is not null and (select count(*) from public.talk_knocks k where k.run = t.run and k.network = net and k.created_at > now() - interval '30 seconds') >= 12) then raise exception 'Many people are joining at the moment. Try again in half a minute.'; end if;
  insert into public.talk_knocks (talk_id, run, network, offer) values (p_talk, t.run, net, p_offer) returning id into made;
  return made;
end $$;
-- The answer is handed out once and then erased
create or replace function public.knock_answer(p_knock uuid) returns text language sql security definer set search_path = '' as $$
  delete from public.talk_knocks k where k.id = p_knock and k.answer is not null returning k.answer
$$;

revoke execute on function public.talk_is_live(public.talks), public.may_speak(public.talks), public.gallery_talks(uuid), public.next_talks(), public.save_talk(uuid, uuid, text, text, timestamptz, int, text, text), public.remove_talk(uuid),
  public.start_talk(uuid), public.talk_door(uuid), public.answer_knock(uuid, uuid, text), public.end_talk(uuid), public.knock(uuid, text), public.knock_answer(uuid) from public, anon, authenticated;
grant execute on function public.gallery_talks(uuid), public.next_talks(), public.knock(uuid, text), public.knock_answer(uuid) to anon, authenticated;
grant execute on function public.save_talk(uuid, uuid, text, text, timestamptz, int, text, text), public.remove_talk(uuid), public.start_talk(uuid), public.talk_door(uuid), public.answer_knock(uuid, uuid, text), public.end_talk(uuid) to authenticated;

-- The result you see after pressing Run. Empty means: create your account on my.html first, then run this file again.
select u.email as gallery_owner from public.publishers p join auth.users u on u.id = p.user_id where p.is_owner;
