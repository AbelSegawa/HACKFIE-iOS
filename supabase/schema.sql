create extension if not exists pgcrypto;

-- USER PROFILES
create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    username text not null unique,
    full_name text,
    bio text,
    avatar_url text,
    created_at timestamptz default now(),
    constraint username_length
        check (char_length(username) between 3 and 24)
);

-- CONVERSATIONS
create table if not exists public.conversations (
    id uuid primary key default gen_random_uuid(),
    is_group boolean not null default false,
    title text,
    created_by uuid not null references auth.users(id),
    created_at timestamptz default now()
);

-- CONVERSATION MEMBERS
create table if not exists public.conversation_members (
    conversation_id uuid references public.conversations(id)
        on delete cascade,
    user_id uuid references auth.users(id)
        on delete cascade,
    joined_at timestamptz default now(),
    primary key (conversation_id, user_id)
);

-- MESSAGES
create table if not exists public.messages (
    id uuid primary key default gen_random_uuid(),
    conversation_id uuid references public.conversations(id)
        on delete cascade,
    sender_id uuid references auth.users(id)
        on delete cascade,
    body text not null
        check (char_length(body) between 1 and 5000),
    created_at timestamptz default now()
);

create index if not exists messages_conversation_created_idx
on public.messages(conversation_id, created_at);

create index if not exists members_user_idx
on public.conversation_members(user_id);

-- CREATE PROFILE AUTOMATICALLY WHEN A USER REGISTERS
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    chosen_username text;
begin
    chosen_username := lower(coalesce(
        new.raw_user_meta_data ->> 'username',
        'user_' || left(new.id::text, 8)
    ));

    insert into public.profiles (
        id,
        username,
        full_name
    )
    values (
        new.id,
        chosen_username,
        nullif(new.raw_user_meta_data ->> 'full_name', '')
    )
    on conflict (id) do nothing;

    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
after insert on auth.users
for each row
execute procedure public.handle_new_user();

-- MEMBERSHIP CHECK WITHOUT RECURSIVE RLS
create or replace function public.is_conversation_member(
    target_conversation uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.conversation_members cm
        where cm.conversation_id = target_conversation
        and cm.user_id = auth.uid()
    );
$$;

-- ENABLE SECURITY
alter table public.profiles enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;

-- PROFILE POLICIES
create policy "Profiles visible to signed-in users"
on public.profiles
for select to authenticated
using (true);

create policy "Users update their own profile"
on public.profiles
for update to authenticated
using (id = auth.uid())
with check (id = auth.uid());

-- CONVERSATION POLICIES
create policy "Members read conversations"
on public.conversations
for select to authenticated
using (public.is_conversation_member(id));

create policy "Members read memberships"
on public.conversation_members
for select to authenticated
using (public.is_conversation_member(conversation_id));

-- MESSAGE POLICIES
create policy "Members read messages"
on public.messages
for select to authenticated
using (public.is_conversation_member(conversation_id));

create policy "Members send their own messages"
on public.messages
for insert to authenticated
with check (
    sender_id = auth.uid()
    and public.is_conversation_member(conversation_id)
);

-- DATA API PERMISSIONS
grant usage on schema public to authenticated;

grant select, update
on public.profiles to authenticated;

grant select
on public.conversations, public.conversation_members
to authenticated;

grant select, insert
on public.messages to authenticated;

grant execute
on function public.is_conversation_member(uuid)
to authenticated;

-- CREATE OR REUSE A DIRECT CHAT
create or replace function public.start_direct_chat(
    other_user_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    me uuid := auth.uid();
    existing_id uuid;
    new_id uuid;
begin
    if me is null then
        raise exception 'You must sign in first';
    end if;

    if other_user_id is null or other_user_id = me then
        raise exception 'Choose another user';
    end if;

    if not exists (
        select 1 from auth.users where id = other_user_id
    ) then
        raise exception 'User not found';
    end if;

    select c.id into existing_id
    from public.conversations c
    where c.is_group = false
    and exists (
        select 1 from public.conversation_members a
        where a.conversation_id = c.id
        and a.user_id = me
    )
    and exists (
        select 1 from public.conversation_members b
        where b.conversation_id = c.id
        and b.user_id = other_user_id
    )
    and (
        select count(*)
        from public.conversation_members m
        where m.conversation_id = c.id
    ) = 2
    limit 1;

    if existing_id is not null then
        return existing_id;
    end if;

    insert into public.conversations (
        is_group,
        created_by
    )
    values (false, me)
    returning id into new_id;

    insert into public.conversation_members (
        conversation_id,
        user_id
    )
    values
        (new_id, me),
        (new_id, other_user_id);

    return new_id;
end;
$$;

grant execute
on function public.start_direct_chat(uuid)
to authenticated;

-- LIST CURRENT USER'S DIRECT CHATS
create or replace function public.list_my_chats()
returns table (
    conversation_id uuid,
    other_user_id uuid,
    username text,
    full_name text,
    last_message text,
    last_message_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
    select
        c.id,
        p.id,
        p.username,
        p.full_name,
        lm.body,
        lm.created_at
    from public.conversations c
    join public.conversation_members mine
        on mine.conversation_id = c.id
        and mine.user_id = auth.uid()
    join public.conversation_members theirs
        on theirs.conversation_id = c.id
        and theirs.user_id <> auth.uid()
    join public.profiles p on p.id = theirs.user_id
    left join lateral (
        select m.body, m.created_at
        from public.messages m
        where m.conversation_id = c.id
        order by m.created_at desc
        limit 1
    ) lm on true
    where c.is_group = false
    order by coalesce(lm.created_at, c.created_at) desc;
$$;

grant execute
on function public.list_my_chats()
to authenticated;

-- PRIVATE MEDIA STORAGE
insert into storage.buckets (id, name, public)
values ('hackfie-media', 'hackfie-media', false)
on conflict (id) do nothing;

create policy "Users upload to their own media folder"
on storage.objects
for insert to authenticated
with check (
    bucket_id = 'hackfie-media'
    and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Users read their own media folder"
on storage.objects
for select to authenticated
using (
    bucket_id = 'hackfie-media'
    and (storage.foldername(name))[1] = auth.uid()::text
);

-- ADD MESSAGES TO REALTIME PUBLICATION
do $$
begin
    if not exists (
        select 1
        from pg_publication_tables
        where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'messages'
    ) then
        alter publication supabase_realtime
        add table public.messages;
    end if;
end $$;