-- Database setup for the online gallery (accounts, private drafts, publishing, home screen, private galleries, works from artists, guestbooks).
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

create or replace function public.set_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at := clock_timestamp(); return new; end $$;
drop trigger if exists exhibitions_updated on public.exhibitions;
create trigger exhibitions_updated before update on public.exhibitions for each row execute function public.set_updated_at();

-- ---- Helpers for the rules below ----
create or replace function public.owns_exhibition(p_id text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.exhibitions e where e.id::text = p_id and e.owner = auth.uid())
$$;
create or replace function public.can_add_exhibition() returns boolean language sql stable security definer set search_path = '' as $$
  select (select count(*) from public.exhibitions e where e.owner = auth.uid()) < (select max_exhibitions from public.limits)
$$;
create or replace function public.my_storage() returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce(sum((o.metadata ->> 'size')::bigint), 0)::bigint from storage.objects o
  where (o.bucket_id = 'exhibitions' and split_part(o.name, '/', 1) in (select e.id::text from public.exhibitions e where e.owner = auth.uid()))
    or (o.bucket_id = 'works' and split_part(o.name, '/', 1) = auth.uid()::text)
$$;
create or replace function public.has_storage_left() returns boolean language sql stable security definer set search_path = '' as $$
  select public.my_storage() < (select max_bytes from public.limits)
$$;
create or replace function public.is_open(p_opens timestamptz, p_closes timestamptz) returns boolean language sql stable set search_path = '' as $$
  select (p_opens is null or p_opens <= now()) and (p_closes is null or p_closes > now())
$$;
create or replace function public.may_publish(p_user uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select (select anyone_can_publish from public.limits) or exists (select 1 from public.publishers p where p.user_id = p_user and p.approved)
$$;
create or replace function public.may_visit(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.publications p where p.exhibition_id = p_id and not p.private) or public.owns_exhibition(p_id::text)
    or exists (select 1 from public.guests g join auth.users u on lower(u.email) = g.email where g.exhibition_id = p_id and u.id = auth.uid() and u.email_confirmed_at is not null)
$$;
create or replace function public.file_is_on_show(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.publications p join public.exhibitions e on e.id = p.exhibition_id
    where p.exhibition_id::text = split_part(p_name, '/', 1) and public.may_publish(e.owner) and public.is_open(p.opens_at, p.closes_at) and public.may_visit(p.exhibition_id)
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
    where p.exhibition_id = p_id and public.may_publish(e.owner) and public.is_open(p.opens_at, p.closes_at) and public.may_visit(p_id))
$$;

-- ---- Who can do what ----
alter table public.limits enable row level security;
alter table public.exhibitions enable row level security;
alter table public.publications enable row level security;
alter table public.publishers enable row level security;              -- no rules: only the functions below can read or change it
alter table public.works enable row level security;
alter table public.invitations enable row level security;
alter table public.submissions enable row level security;
alter table public.guests enable row level security;
alter table public.comments enable row level security;                -- no rules: only the functions below can read or change it
revoke all on public.limits, public.exhibitions, public.publications, public.publishers, public.works, public.invitations, public.submissions, public.guests, public.comments from anon, authenticated;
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
create or replace function public.ask_to_publish() returns void language sql security definer set search_path = '' as $$
  insert into public.publishers as p (user_id, asked_at) values (auth.uid(), now()) on conflict (user_id) do update set asked_at = coalesce(p.asked_at, now())
$$;
create or replace function public.list_people() returns table (id uuid, email text, approved boolean, asked_at timestamptz, on_show bigint) language sql stable security definer set search_path = '' as $$
  select u.id, u.email::text, coalesce(p.approved, false), p.asked_at,
    (select count(*) from public.publications x join public.exhibitions e on e.id = x.exhibition_id where e.owner = u.id)
  from auth.users u left join public.publishers p on p.user_id = u.id
  where public.publishing_status() = 'owner' and u.email_confirmed_at is not null and not coalesce(p.is_owner, false)
  order by (p.asked_at is not null and not p.approved) desc, u.created_at desc limit 500
$$;
create or replace function public.set_publisher(p_user uuid, p_approved boolean) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.publishing_status() <> 'owner' then raise exception 'Only the gallery owner can do this.'; end if;
  insert into public.publishers (user_id, approved) values (p_user, p_approved)
    on conflict (user_id) do update set approved = excluded.approved, asked_at = null where not publishers.is_owner;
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
declare e public.exhibitions;
begin
  select * into e from public.exhibitions x where x.id = p_id and x.owner = auth.uid();
  if not found then raise exception 'This exhibition was not found in your account.'; end if;
  if not public.may_publish(auth.uid()) then raise exception 'Your account needs approval from the gallery before it can publish.'; end if;
  if p_content or not exists (select 1 from public.publications p where p.exhibition_id = p_id) then
    if json_typeof(e.data -> 'rooms') is distinct from 'array' or json_array_length(e.data -> 'rooms') = 0 then
      raise exception 'Open this exhibition in the editor and save it online before you publish it.';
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
    'cover', p.cover, 'works', p.works, 'rooms', p.rooms, 'opens_at', p.opens_at, 'closes_at', p.closes_at)
$$;
create or replace function public.list_galleries(p_offset int default 0) returns json language sql stable security definer set search_path = '' as $$
  with open as (
    select p.exhibition_id, p.is_main, p.published_at from public.publications p join public.exhibitions e on e.id = p.exhibition_id
    where not p.private and public.is_open(p.opens_at, p.closes_at) and public.may_publish(e.owner)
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
  where p.private and (p.closes_at is null or p.closes_at > now()) and public.may_publish(e.owner) and public.may_visit(p.exhibition_id)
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
create or replace function public.get_exhibition(p_slug text) returns json language sql stable security definer set search_path = '' as $$
  select case when not public.may_visit(p.exhibition_id) then json_build_object('status', 'private')
    when public.is_open(p.opens_at, p.closes_at)
    then json_build_object('status', 'open', 'title', p.title, 'closes_at', p.closes_at, 'id', p.exhibition_id, 'data', p.data, 'files', p.files)
    else json_build_object('status', case when p.closes_at <= now() then 'closed' else 'soon' end, 'title', p.title, 'opens_at', p.opens_at, 'closes_at', p.closes_at) end
  from public.publications p join public.exhibitions e on e.id = p.exhibition_id where p.slug = p_slug and public.may_publish(e.owner)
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
    select c.*, coalesce(c.author = auth.uid(), false) as mine, c.private and not coalesce(secret, true) as hidden
    from public.comments c where c.exhibition_id = p_id
  ), allowed as (select * from readable r where not r.hidden or r.mine or moderator),
  page as (select * from allowed a where p_before is null or a.created_at < p_before order by a.created_at desc limit 31)
  select json_build_object('count', (select count(*) from allowed), 'can_write', visible and auth.uid() is not null, 'more', (select count(*) > 30 from page),
    'list', (select coalesce(json_agg(json_build_object('id', x.id, 'name', x.name, 'body', x.body, 'created_at', x.created_at, 'host', x.author = e.owner,
      'hidden', x.hidden, 'mine', x.mine, 'can_remove', x.mine or moderator) order by x.created_at desc), '[]')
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

revoke execute on function public.set_updated_at(), public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(),
  public.is_open(timestamptz, timestamptz), public.file_is_on_show(text), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean, boolean, text, text, text[]), public.get_exhibition(text),
  public.may_visit(uuid), public.gallery_card(public.publications), public.list_galleries(int), public.list_private_galleries(), public.set_main_gallery(uuid),
  public.may_publish(uuid), public.can_add_work(), public.owns_work(uuid), public.work_sent_to_me(uuid), public.work_file_sent_to_me(text), public.publishing_status(), public.ask_to_publish(),
  public.list_people(), public.set_publisher(uuid, boolean), public.get_invitation(uuid), public.send_work(uuid, uuid),
  public.can_see_gallery(uuid), public.can_moderate(uuid), public.list_comments(uuid, timestamptz), public.add_comment(uuid, text, text), public.remove_comment(uuid) from public, anon, authenticated;
grant execute on function public.add_comment(uuid, text, text), public.remove_comment(uuid) to authenticated;
grant execute on function public.list_comments(uuid, timestamptz) to anon, authenticated;
grant execute on function public.can_add_work(), public.owns_work(uuid), public.work_sent_to_me(uuid), public.work_file_sent_to_me(text), public.publishing_status(), public.ask_to_publish(),
  public.list_people(), public.set_publisher(uuid, boolean), public.send_work(uuid, uuid) to authenticated;
grant execute on function public.get_invitation(uuid) to anon, authenticated;
grant execute on function public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean, boolean, text, text, text[]),
  public.list_private_galleries(), public.set_main_gallery(uuid) to authenticated;
grant execute on function public.file_is_on_show(text), public.get_exhibition(text), public.list_galleries(int) to anon, authenticated;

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

-- The result you see after pressing Run. Empty means: create your account on my.html first, then run this file again.
select u.email as gallery_owner from public.publishers p join auth.users u on u.id = p.user_id where p.is_owner;
