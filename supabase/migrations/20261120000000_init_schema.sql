-- =====================================================================
-- CampusConnect – initial schema (migration 1 of 2)
--
-- Apply with the Supabase CLI:   supabase db push
-- …or paste into Dashboard → SQL Editor → Run (it is idempotent).
--
--   1. Tables + constraints
--   2. Indexes
--   3. Triggers (profile on sign-up, event capacity)
--   4. Views the app reads from
--   5. Privileges (column-level) – what each role may touch at all
--   6. Row Level Security – which ROWS each user may touch
--   7. Storage buckets + policies
--
-- Security model in one sentence: anonymous visitors get nothing; signed-in
-- students can read everything and can only write their own rows, and only
-- the columns the app actually needs.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------

-- One row per student. `id` IS the auth user's id (1-to-1 with auth.users).
create table if not exists public.profiles (
    id            uuid primary key references auth.users (id) on delete cascade,
    full_name     text not null check (char_length(full_name) between 2 and 60),
    department    text not null default 'Other' check (char_length(department) between 1 and 60),
    academic_year int  not null default 1 check (academic_year between 1 and 5),
    bio           text not null default '' check (char_length(bio) <= 160),
    avatar_url    text check (avatar_url is null or avatar_url ~ '^https://'),
    created_at    timestamptz not null default now()
);

create table if not exists public.posts (
    id         uuid primary key default gen_random_uuid(),
    author_id  uuid not null references public.profiles (id) on delete cascade,
    content    text not null check (char_length(btrim(content)) between 1 and 500),
    image_url  text check (image_url is null or image_url ~ '^https://'),
    category   text not null default 'general'
               check (category in ('general', 'academics', 'clubs', 'sports', 'housing')),
    created_at timestamptz not null default now()
);

-- Join table (many-to-many). The composite primary key makes a double like impossible.
create table if not exists public.post_likes (
    post_id    uuid not null references public.posts (id) on delete cascade,
    user_id    uuid not null references public.profiles (id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (post_id, user_id)
);

create table if not exists public.events (
    id              uuid primary key default gen_random_uuid(),
    title           text not null check (char_length(title) between 1 and 120),
    description     text not null default '' check (char_length(description) <= 2000),
    location        text not null check (char_length(location) between 1 and 120),
    starts_at       timestamptz not null,
    ends_at         timestamptz not null,
    category        text not null default 'social'
                    check (category in ('academic', 'social', 'sports', 'career', 'arts', 'tech')),
    host_name       text not null,
    capacity        int check (capacity is null or capacity > 0),
    cover_image_url text check (cover_image_url is null or cover_image_url ~ '^https://'),
    created_by      uuid references public.profiles (id) on delete set null,
    created_at      timestamptz not null default now(),
    check (ends_at > starts_at)
);

create table if not exists public.event_registrations (
    event_id   uuid not null references public.events (id) on delete cascade,
    user_id    uuid not null references public.profiles (id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (event_id, user_id)
);

create table if not exists public.lost_found_items (
    id          uuid primary key default gen_random_uuid(),
    owner_id    uuid not null references public.profiles (id) on delete cascade,
    kind        text not null check (kind in ('lost', 'found')),
    title       text not null check (char_length(btrim(title)) between 1 and 80),
    description text not null default '' check (char_length(description) <= 500),
    location    text not null check (char_length(btrim(location)) between 1 and 80),
    category    text not null default 'other'
                check (category in ('electronics', 'keys', 'id_card', 'wallet', 'clothing', 'books', 'bottle', 'other')),
    image_url   text check (image_url is null or image_url ~ '^https://'),
    status      text not null default 'open' check (status in ('open', 'resolved')),
    created_at  timestamptz not null default now()
);


-- ---------------------------------------------------------------------
-- 2. INDEXES – for every column the app sorts/filters by, and every
--    foreign key not already covered by a primary key.
-- ---------------------------------------------------------------------
create index if not exists posts_created_at_idx       on public.posts (created_at desc);
create index if not exists posts_author_id_idx        on public.posts (author_id);
create index if not exists post_likes_user_id_idx     on public.post_likes (user_id);
create index if not exists events_starts_at_idx       on public.events (starts_at);
create index if not exists events_ends_at_idx         on public.events (ends_at);
create index if not exists events_created_by_idx      on public.events (created_by);
create index if not exists event_reg_user_id_idx      on public.event_registrations (user_id);
create index if not exists lost_found_created_at_idx  on public.lost_found_items (created_at desc);
create index if not exists lost_found_owner_id_idx    on public.lost_found_items (owner_id);


-- ---------------------------------------------------------------------
-- 3. TRIGGERS
-- ---------------------------------------------------------------------

-- 3a. Create the profile row on sign-up from the metadata the app sends.
--     Metadata is user-controlled, so every value is cleaned and clamped:
--     bad input falls back to a default instead of breaking sign-up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    meta      jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
    v_name    text  := left(btrim(coalesce(meta ->> 'full_name', '')), 60);
    v_dept    text  := left(btrim(coalesce(meta ->> 'department', '')), 60);
    v_year    text  := meta ->> 'academic_year';
begin
    if char_length(v_name) < 2 then
        v_name := left(split_part(coalesce(new.email, ''), '@', 1), 60);
    end if;
    if char_length(v_name) < 2 then
        v_name := 'Student';
    end if;
    if v_dept = '' then
        v_dept := 'Other';
    end if;

    insert into public.profiles (id, full_name, department, academic_year)
    values (
        new.id,
        v_name,
        v_dept,
        case when v_year ~ '^[1-5]$' then v_year::int else 1 end
    )
    on conflict (id) do nothing;
    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();

-- 3b. Enforce event capacity safely. Locking the event row means two
--     students grabbing the last spot at the same moment can't both get in
--     (a check inside an RLS policy can't prevent that race).
create or replace function public.enforce_event_registration()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_capacity int;
    v_ends_at  timestamptz;
    v_count    int;
begin
    select capacity, ends_at into v_capacity, v_ends_at
    from public.events
    where id = new.event_id
    for update;

    if not found then
        raise exception 'This event no longer exists.' using errcode = 'P0002';
    end if;
    if v_ends_at < now() then
        raise exception 'This event has already ended.' using errcode = 'P0001';
    end if;

    -- Already registered: skip silently (the insert becomes a no-op).
    if exists (select 1 from public.event_registrations
               where event_id = new.event_id and user_id = new.user_id) then
        return null;
    end if;

    if v_capacity is not null then
        select count(*) into v_count from public.event_registrations where event_id = new.event_id;
        if v_count >= v_capacity then
            raise exception 'Sorry, this event is full.' using errcode = 'P0001';
        end if;
    end if;
    return new;
end;
$$;

drop trigger if exists enforce_event_registration on public.event_registrations;
create trigger enforce_event_registration
    before insert on public.event_registrations
    for each row execute function public.enforce_event_registration();


-- ---------------------------------------------------------------------
-- 4. VIEWS – pre-joined data so each screen needs one request.
--    security_invoker = true → the view runs with the CALLER's rights, so
--    RLS on the underlying tables still applies.
-- ---------------------------------------------------------------------
create or replace view public.feed_posts
with (security_invoker = true) as
select
    p.id,
    p.author_id,
    p.content,
    p.image_url,
    p.category,
    p.created_at,
    (select count(*) from public.post_likes l where l.post_id = p.id)::int as like_count,
    exists (select 1 from public.post_likes l where l.post_id = p.id and l.user_id = (select auth.uid())) as liked_by_me,
    pr.full_name     as author_name,
    pr.department    as author_department,
    pr.academic_year as author_year,
    pr.avatar_url    as author_avatar_url
from public.posts p
join public.profiles pr on pr.id = p.author_id;

create or replace view public.events_feed
with (security_invoker = true) as
select
    e.id,
    e.title,
    e.description,
    e.location,
    e.starts_at,
    e.ends_at,
    e.category,
    e.host_name,
    e.capacity,
    e.cover_image_url,
    (select count(*) from public.event_registrations r where r.event_id = e.id)::int as attendee_count,
    exists (select 1 from public.event_registrations r where r.event_id = e.id and r.user_id = (select auth.uid())) as is_registered
from public.events e;

create or replace view public.lost_found_feed
with (security_invoker = true) as
select
    i.id,
    i.owner_id,
    i.kind,
    i.title,
    i.description,
    i.location,
    i.category,
    i.image_url,
    i.status,
    i.created_at,
    pr.full_name  as owner_name,
    pr.avatar_url as owner_avatar_url
from public.lost_found_items i
join public.profiles pr on pr.id = i.owner_id;


-- ---------------------------------------------------------------------
-- 5. PRIVILEGES
--    Supabase grants ALL on new public tables to `anon` and `authenticated`
--    by default. We narrow that: anon gets nothing, and authenticated may
--    only write the specific columns the app sends. This stops tricks like
--    inserting a post with a future created_at (pinning it to the top of
--    the feed) or creating a listing that is already "resolved".
-- ---------------------------------------------------------------------
revoke all on public.profiles, public.posts, public.post_likes, public.events,
              public.event_registrations, public.lost_found_items,
              public.feed_posts, public.events_feed, public.lost_found_feed
    from anon;

revoke insert, update, delete, truncate, references, trigger
    on public.profiles, public.posts, public.post_likes, public.events,
       public.event_registrations, public.lost_found_items,
       public.feed_posts, public.events_feed, public.lost_found_feed
    from authenticated;

grant select on public.profiles, public.posts, public.post_likes, public.events,
                public.event_registrations, public.lost_found_items,
                public.feed_posts, public.events_feed, public.lost_found_feed
    to authenticated;

grant update (full_name, department, academic_year, bio, avatar_url) on public.profiles to authenticated;

grant insert (id, author_id, content, image_url, category) on public.posts to authenticated;
grant delete on public.posts to authenticated;

grant insert (post_id, user_id) on public.post_likes to authenticated;
grant delete on public.post_likes to authenticated;

grant insert (event_id, user_id) on public.event_registrations to authenticated;
grant delete on public.event_registrations to authenticated;

grant insert (id, owner_id, kind, title, description, location, category, image_url) on public.lost_found_items to authenticated;
grant update (kind, title, description, location, category, image_url, status) on public.lost_found_items to authenticated;
grant delete on public.lost_found_items to authenticated;

-- events: read-only from the app (admins manage them in the dashboard).


-- ---------------------------------------------------------------------
-- 6. ROW LEVEL SECURITY
--    `(select auth.uid())` instead of `auth.uid()` lets Postgres evaluate
--    the user id once per query instead of once per row (Supabase advisor
--    rule "auth_rls_initplan").
-- ---------------------------------------------------------------------
alter table public.profiles            enable row level security;
alter table public.posts               enable row level security;
alter table public.post_likes          enable row level security;
alter table public.events              enable row level security;
alter table public.event_registrations enable row level security;
alter table public.lost_found_items    enable row level security;

-- profiles
drop policy if exists "profiles: read when signed in" on public.profiles;
create policy "profiles: read when signed in" on public.profiles
    for select to authenticated using (true);
drop policy if exists "profiles: update own" on public.profiles;
create policy "profiles: update own" on public.profiles
    for update to authenticated
    using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- posts
drop policy if exists "posts: read when signed in" on public.posts;
create policy "posts: read when signed in" on public.posts
    for select to authenticated using (true);
drop policy if exists "posts: create as self" on public.posts;
create policy "posts: create as self" on public.posts
    for insert to authenticated with check (author_id = (select auth.uid()));
drop policy if exists "posts: delete own" on public.posts;
create policy "posts: delete own" on public.posts
    for delete to authenticated using (author_id = (select auth.uid()));

-- post_likes
drop policy if exists "likes: read when signed in" on public.post_likes;
create policy "likes: read when signed in" on public.post_likes
    for select to authenticated using (true);
drop policy if exists "likes: like as self" on public.post_likes;
create policy "likes: like as self" on public.post_likes
    for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "likes: unlike own" on public.post_likes;
create policy "likes: unlike own" on public.post_likes
    for delete to authenticated using (user_id = (select auth.uid()));

-- events
drop policy if exists "events: read when signed in" on public.events;
create policy "events: read when signed in" on public.events
    for select to authenticated using (true);

-- event_registrations (capacity + ended-event checks live in the trigger above)
drop policy if exists "registrations: read when signed in" on public.event_registrations;
create policy "registrations: read when signed in" on public.event_registrations
    for select to authenticated using (true);
drop policy if exists "registrations: register self" on public.event_registrations;
create policy "registrations: register self" on public.event_registrations
    for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "registrations: cancel own" on public.event_registrations;
create policy "registrations: cancel own" on public.event_registrations
    for delete to authenticated using (user_id = (select auth.uid()));

-- lost_found_items
drop policy if exists "items: read when signed in" on public.lost_found_items;
create policy "items: read when signed in" on public.lost_found_items
    for select to authenticated using (true);
drop policy if exists "items: create as self" on public.lost_found_items;
create policy "items: create as self" on public.lost_found_items
    for insert to authenticated with check (owner_id = (select auth.uid()));
drop policy if exists "items: update own" on public.lost_found_items;
create policy "items: update own" on public.lost_found_items
    for update to authenticated
    using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
drop policy if exists "items: delete own" on public.lost_found_items;
create policy "items: delete own" on public.lost_found_items
    for delete to authenticated using (owner_id = (select auth.uid()));


-- ---------------------------------------------------------------------
-- 7. STORAGE
--    Public-read buckets (images are shown via public URLs), images only,
--    max 5 MB. Users may only upload into a folder named after their own
--    user id: <bucket>/<user-id>/<file>.jpg
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
    ('avatars',     'avatars',     true, 5242880, array['image/jpeg', 'image/png', 'image/heic', 'image/webp']),
    ('post-images', 'post-images', true, 5242880, array['image/jpeg', 'image/png', 'image/heic', 'image/webp']),
    ('item-images', 'item-images', true, 5242880, array['image/jpeg', 'image/png', 'image/heic', 'image/webp'])
on conflict (id) do update
    set public             = excluded.public,
        file_size_limit    = excluded.file_size_limit,
        allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "images: upload to own folder" on storage.objects;
create policy "images: upload to own folder" on storage.objects
    for insert to authenticated with check (
        bucket_id in ('avatars', 'post-images', 'item-images')
        and (storage.foldername(name))[1] = (select auth.uid())::text
    );

drop policy if exists "images: update own" on storage.objects;  -- removed: the app never overwrites files

drop policy if exists "images: delete own" on storage.objects;
create policy "images: delete own" on storage.objects
    for delete to authenticated using (
        bucket_id in ('avatars', 'post-images', 'item-images')
        and (storage.foldername(name))[1] = (select auth.uid())::text
    );
