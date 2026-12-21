-- =====================================================================
-- Günüm — Supabase sxemi
-- Supabase → SQL Editor → bu faylın hamısını yapışdırın və "Run" basın.
-- =====================================================================

-- ---------- Sinxronizasiya qoruyucusu ----------
-- 1) Köhnə updated_at ilə gələn yazını rədd edir ("son yazan qalib gəlir").
-- 2) Hər qəbul olunan yazıda synced_at = indi (cihazlar yalnız dəyişənləri çəkir).
-- 3) Sətrin sahibini dəyişməyə icazə vermir.
create or replace function public.gunum_sync_guard()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'UPDATE' then
    if new.updated_at < old.updated_at then
      return null; -- daha köhnə versiya: yazma
    end if;
    new.user_id := old.user_id;
  end if;
  new.synced_at := clock_timestamp();
  return new;
end;
$$;

-- ---------- Tapşırıqlar ----------
create table if not exists public.tasks (
  id           uuid primary key,
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title        text not null check (char_length(title) between 1 and 200),
  due_date     date,                                   -- null = tarixsiz siyahı
  due_time     text check (due_time ~ '^[0-2][0-9]:[0-5][0-9]$'),
  priority     text not null default 'normal' check (priority in ('normal', 'high')),
  remind       boolean not null default false,
  done_at      timestamptz,
  carry_count  integer not null default 0,
  origin_date  date,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  synced_at    timestamptz not null default now()
);
create index if not exists tasks_user_synced on public.tasks (user_id, synced_at);
create index if not exists tasks_reminders on public.tasks (due_date, due_time) where remind and done_at is null and deleted_at is null;

-- ---------- Vərdişlər ----------
create table if not exists public.habits (
  id           uuid primary key,
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title        text not null check (char_length(title) between 1 and 200),
  weekdays     smallint[] not null default '{1,2,3,4,5,6,7}',   -- ISO: 1 = bazar ertəsi ... 7 = bazar
  remind_time  text check (remind_time ~ '^[0-2][0-9]:[0-5][0-9]$'),
  start_date   date not null,
  archived_at  date,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  synced_at    timestamptz not null default now()
);
create index if not exists habits_user_synced on public.habits (user_id, synced_at);

-- ---------- Vərdiş icrası (gün-gün) ----------
-- id = '<habit_id>_<YYYY-MM-DD>' — eyni gün üçün iki cihaz eyni sətri yeniləyir.
create table if not exists public.habit_logs (
  id           text primary key,
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  habit_id     uuid not null references public.habits (id) on delete cascade,
  day          date not null,
  done         boolean not null default false,
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  synced_at    timestamptz not null default now()
);
create index if not exists habit_logs_user_synced on public.habit_logs (user_id, synced_at);
create index if not exists habit_logs_day on public.habit_logs (user_id, day);

-- ---------- Profil ayarları ----------
create table if not exists public.profiles (
  user_id         uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  timezone        text not null default 'Asia/Baku',
  day_start_hour  smallint not null default 0 check (day_start_hour between 0 and 6),
  morning_time    text check (morning_time ~ '^[0-2][0-9]:[0-5][0-9]$'),
  updated_at      timestamptz not null default now(),
  synced_at       timestamptz not null default now()
);

-- ---------- Push abunəlikləri ----------
create table if not exists public.push_subscriptions (
  endpoint    text primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  p256dh      text not null,
  auth        text not null,
  created_at  timestamptz not null default now()
);
create index if not exists push_subscriptions_user on public.push_subscriptions (user_id);

-- ---------- Göndərilmiş bildirişlər (təkrarın qarşısını alır; yalnız server istifadə edir) ----------
create table if not exists public.sent_notifications (
  key         text primary key,
  created_at  timestamptz not null default now()
);

-- ---------- Triggerlər ----------
drop trigger if exists tasks_guard on public.tasks;
create trigger tasks_guard before insert or update on public.tasks
  for each row execute function public.gunum_sync_guard();

drop trigger if exists habits_guard on public.habits;
create trigger habits_guard before insert or update on public.habits
  for each row execute function public.gunum_sync_guard();

drop trigger if exists habit_logs_guard on public.habit_logs;
create trigger habit_logs_guard before insert or update on public.habit_logs
  for each row execute function public.gunum_sync_guard();

drop trigger if exists profiles_guard on public.profiles;
create trigger profiles_guard before insert or update on public.profiles
  for each row execute function public.gunum_sync_guard();

-- ---------- Row Level Security: hər istifadəçi yalnız öz datasını görür ----------
alter table public.tasks              enable row level security;
alter table public.habits             enable row level security;
alter table public.habit_logs         enable row level security;
alter table public.profiles           enable row level security;
alter table public.push_subscriptions enable row level security;
alter table public.sent_notifications enable row level security; -- siyasət yoxdur = istifadəçilər üçün bağlı

do $$
declare t text;
begin
  foreach t in array array['tasks', 'habits', 'habit_logs', 'profiles', 'push_subscriptions'] loop
    execute format('drop policy if exists "own_select" on public.%I', t);
    execute format('drop policy if exists "own_insert" on public.%I', t);
    execute format('drop policy if exists "own_update" on public.%I', t);
    execute format('drop policy if exists "own_delete" on public.%I', t);
    execute format('create policy "own_select" on public.%I for select to authenticated using (user_id = (select auth.uid()))', t);
    execute format('create policy "own_insert" on public.%I for insert to authenticated with check (user_id = (select auth.uid()))', t);
    execute format('create policy "own_update" on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format('create policy "own_delete" on public.%I for delete to authenticated using (user_id = (select auth.uid()))', t);
  end loop;
end $$;

-- ---------- Hesabın silinməsi ----------
-- İstifadəçi öz hesabını silir; bütün cədvəllər "on delete cascade" ilə təmizlənir.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
