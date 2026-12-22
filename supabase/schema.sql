-- Database setup for the online gallery (accounts, private drafts, publishing).
-- In Supabase: SQL Editor > New query > paste this whole file > Run. It is safe to run again after an update.

-- ---- Limits. Change the numbers here, or later in the Table Editor (table "limits"). ----
create table if not exists public.limits (
  id boolean primary key default true check (id),            -- there is only ever one row
  max_exhibitions int not null default 5,                    -- exhibitions per person
  max_bytes bigint not null default 100000000                -- stored files per person (100 MB; the whole free plan holds 1 GB)
);
insert into public.limits default values on conflict do nothing;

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
  where o.bucket_id = 'exhibitions' and split_part(o.name, '/', 1) in (select e.id::text from public.exhibitions e where e.owner = auth.uid())
$$;
create or replace function public.has_storage_left() returns boolean language sql stable security definer set search_path = '' as $$
  select public.my_storage() < (select max_bytes from public.limits)
$$;
create or replace function public.is_open(p_opens timestamptz, p_closes timestamptz) returns boolean language sql stable set search_path = '' as $$
  select (p_opens is null or p_opens <= now()) and (p_closes is null or p_closes > now())
$$;
create or replace function public.file_is_on_show(p_name text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.publications p
    where p.exhibition_id::text = split_part(p_name, '/', 1) and public.is_open(p.opens_at, p.closes_at)
      and exists (select 1 from jsonb_each_text(p.files) f where f.value = split_part(p_name, '/', 2)))
$$;

-- ---- Who can do what ----
alter table public.limits enable row level security;
alter table public.exhibitions enable row level security;
alter table public.publications enable row level security;
revoke all on public.limits, public.exhibitions, public.publications from anon, authenticated;
grant select on public.limits to authenticated;
grant select, delete on public.exhibitions to authenticated;
grant insert (title, data, files), update (title, data, files) on public.exhibitions to authenticated;
grant select, delete on public.publications to authenticated;         -- publishing itself goes through publish_exhibition below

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

-- ---- Publish, or change the link and dates. p_content = true also copies the latest draft. ----
create or replace function public.publish_exhibition(p_id uuid, p_slug text, p_opens timestamptz default null, p_closes timestamptz default null, p_content boolean default true)
returns void language plpgsql security definer set search_path = '' as $$
declare e public.exhibitions;
begin
  select * into e from public.exhibitions x where x.id = p_id and x.owner = auth.uid();
  if not found then raise exception 'This exhibition was not found in your account.'; end if;
  if p_content or not exists (select 1 from public.publications p where p.exhibition_id = p_id) then
    if json_typeof(e.data -> 'rooms') is distinct from 'array' or json_array_length(e.data -> 'rooms') = 0 then
      raise exception 'Open this exhibition in the editor and save it online before you publish it.';
    end if;
    insert into public.publications as p (exhibition_id, slug, title, data, files, opens_at, closes_at)
    values (e.id, p_slug, e.title, e.data, e.files, p_opens, p_closes)
    on conflict (exhibition_id) do update set slug = excluded.slug, title = excluded.title, data = excluded.data, files = excluded.files,
      opens_at = excluded.opens_at, closes_at = excluded.closes_at, published_at = now();
  else
    update public.publications p set slug = p_slug, opens_at = p_opens, closes_at = p_closes where p.exhibition_id = p_id;
  end if;
end $$;

-- ---- The only thing visitors can ask for: one exhibition by its link. The content is left out unless it is open. ----
create or replace function public.get_exhibition(p_slug text) returns json language sql stable security definer set search_path = '' as $$
  select case when public.is_open(p.opens_at, p.closes_at)
    then json_build_object('status', 'open', 'title', p.title, 'closes_at', p.closes_at, 'id', p.exhibition_id, 'data', p.data, 'files', p.files)
    else json_build_object('status', case when p.closes_at <= now() then 'closed' else 'soon' end, 'title', p.title, 'opens_at', p.opens_at, 'closes_at', p.closes_at) end
  from public.publications p where p.slug = p_slug
$$;

revoke execute on function public.set_updated_at(), public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(),
  public.is_open(timestamptz, timestamptz), public.file_is_on_show(text), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean), public.get_exhibition(text) from public, anon, authenticated;
grant execute on function public.owns_exhibition(text), public.can_add_exhibition(), public.my_storage(), public.has_storage_left(), public.publish_exhibition(uuid, text, timestamptz, timestamptz, boolean) to authenticated;
grant execute on function public.file_is_on_show(text), public.get_exhibition(text) to anon, authenticated;

-- ---- Files: one private bucket. Names are "<exhibition id>/<fingerprint>.<type>" and a stored file never changes. ----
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
