-- Puzless cloud: accounts, progress, medals, and the global medal table.
-- Run this once in the Supabase SQL editor (or via the Supabase CLI).
-- The app stays fully local when SUPABASE_URL and SUPABASE_ANON_KEY are absent.
--
-- XP, coins, levels, and medals are calculated here. The formulas match
-- DatabaseHelper.recordGame and MedalCatalog in the Flutter app.

create or replace function public.level_for_xp(xp integer)
returns integer
language plpgsql
immutable
as $$
declare
  lvl integer := 1;
  required integer := 100;
  accumulated integer := 0;
begin
  if xp is null or xp < 0 then
    return 1;
  end if;
  while accumulated + required <= xp and lvl < 500 loop
    accumulated := accumulated + required;
    lvl := lvl + 1;
    required := trunc(required * 1.3)::integer;
  end loop;
  return lvl;
end;
$$;

create or replace function public.item_price(p_item text)
returns integer
language sql
immutable
as $$
  select case p_item
    when 'avatar_default' then 0
    when 'avatar_rocket' then 60
    when 'avatar_star' then 100
    when 'avatar_flame' then 150
    when 'avatar_palette' then 220
    when 'avatar_martial' then 320
    when 'avatar_crown' then 450
    when 'avatar_diamond' then 650
    when 'bg_default' then 0
    when 'bg_sunset' then 80
    when 'bg_ocean' then 120
    when 'bg_forest' then 160
    when 'bg_midnight' then 220
    when 'bg_neon' then 320
    when 'bg_galaxy' then 450
    else null
  end;
$$;

create or replace function public.is_valid_game(p_game text)
returns boolean
language sql
immutable
as $$
  select p_game in (
    'tic_tac_toe', 'memory', 'slide_puzzle', 'pattern', 'sudoku',
    'color_match', '2048', 'breakout', 'minesweeper', 'hangman', 'tetris'
  );
$$;

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null default 'Jugador',
  total_xp integer not null default 0,
  level integer not null default 1,
  coins integer not null default 0,
  games_played integer not null default 0,
  games_won integer not null default 0,
  current_streak integer not null default 0,
  best_streak integer not null default 0,
  equipped_avatar text not null default 'avatar_default',
  history_imported boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_username_len check (char_length(username) between 1 and 20),
  constraint profiles_xp_nonneg check (total_xp >= 0),
  constraint profiles_coins_nonneg check (coins >= 0)
);

create table if not exists public.game_results (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  client_id text not null,
  game_type text not null,
  difficulty text not null,
  score integer not null default 0,
  time_seconds integer,
  won boolean not null default false,
  played_at timestamptz not null default now(),
  constraint game_results_client unique (user_id, client_id),
  constraint game_results_score_nonneg check (score >= 0)
);

create index if not exists game_results_user_played_idx
  on public.game_results (user_id, played_at);

create table if not exists public.medal_catalog (
  id text primary key,
  metal text not null check (metal in ('bronze', 'silver', 'gold')),
  sort_order integer not null
);

insert into public.medal_catalog (id, metal, sort_order) values
  ('wins_1', 'bronze', 10),
  ('wins_25', 'silver', 20),
  ('wins_100', 'gold', 30),
  ('streak_3', 'bronze', 40),
  ('streak_7', 'silver', 50),
  ('streak_30', 'gold', 60),
  ('level_5', 'silver', 70),
  ('level_11', 'gold', 80),
  ('daily_1', 'bronze', 90),
  ('daily_7', 'silver', 100),
  ('daily_30', 'gold', 110),
  ('collection_all', 'gold', 120)
on conflict (id) do update
  set metal = excluded.metal,
      sort_order = excluded.sort_order;

create table if not exists public.user_medals (
  user_id uuid not null references public.profiles (id) on delete cascade,
  medal_id text not null references public.medal_catalog (id),
  unlocked_at timestamptz not null default now(),
  primary key (user_id, medal_id)
);

create table if not exists public.purchases (
  user_id uuid not null references public.profiles (id) on delete cascade,
  item_id text not null,
  purchased_at timestamptz not null default now(),
  primary key (user_id, item_id)
);

create table if not exists public.daily_completions (
  user_id uuid not null references public.profiles (id) on delete cascade,
  challenge_date date not null,
  game_type text not null,
  score integer not null default 0,
  completed_at timestamptz not null default now(),
  primary key (user_id, challenge_date)
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  chosen text;
begin
  chosen := left(coalesce(nullif(btrim(new.raw_user_meta_data->>'username'), ''), 'Jugador'), 20);
  insert into public.profiles (id, username)
  values (new.id, chosen)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public._build_state(p_user uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  result jsonb;
begin
  select jsonb_build_object(
    'history_imported', p.history_imported,
    'profile', jsonb_build_object(
      'username', p.username,
      'total_xp', p.total_xp,
      'level', p.level,
      'coins', p.coins,
      'games_played', p.games_played,
      'games_won', p.games_won,
      'current_streak', p.current_streak,
      'best_streak', p.best_streak,
      'equipped_avatar', p.equipped_avatar
    ),
    'medals', coalesce((
      select jsonb_agg(m.medal_id order by c.sort_order)
      from public.user_medals m
      join public.medal_catalog c on c.id = m.medal_id
      where m.user_id = p.id
    ), '[]'::jsonb),
    'purchases', coalesce((
      select jsonb_agg(pu.item_id order by pu.item_id)
      from public.purchases pu
      where pu.user_id = p.id
    ), '[]'::jsonb),
    'records', coalesce((
      select jsonb_agg(jsonb_build_object(
        'game_type', s.game_type,
        'best_score', s.best_score,
        'wins', s.wins,
        'played', s.played
      ))
      from (
        select game_type,
               max(score) as best_score,
               count(*) filter (where won) as wins,
               count(*) as played
        from public.game_results
        where user_id = p.id
        group by game_type
      ) s
    ), '[]'::jsonb),
    'dailies', coalesce((
      select jsonb_agg(jsonb_build_object(
        'date', d.challenge_date,
        'game_type', d.game_type,
        'score', d.score
      ) order by d.challenge_date)
      from public.daily_completions d
      where d.user_id = p.id
    ), '[]'::jsonb)
  )
  into result
  from public.profiles p
  where p.id = p_user;

  return result;
end;
$$;

create or replace function public.award_medals(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  wins integer;
  best integer;
  lvl integer;
  daily_count integer;
  distinct_wins integer;
begin
  select games_won, best_streak, level
    into wins, best, lvl
  from public.profiles
  where id = p_user;

  select count(*) into daily_count
  from public.daily_completions
  where user_id = p_user;

  select count(distinct game_type) into distinct_wins
  from public.game_results
  where user_id = p_user and won;

  insert into public.user_medals (user_id, medal_id)
  select p_user, c.id
  from public.medal_catalog c
  where (c.id = 'wins_1' and wins >= 1)
     or (c.id = 'wins_25' and wins >= 25)
     or (c.id = 'wins_100' and wins >= 100)
     or (c.id = 'streak_3' and best >= 3)
     or (c.id = 'streak_7' and best >= 7)
     or (c.id = 'streak_30' and best >= 30)
     or (c.id = 'level_5' and lvl >= 5)
     or (c.id = 'level_11' and lvl >= 11)
     or (c.id = 'daily_1' and daily_count >= 1)
     or (c.id = 'daily_7' and daily_count >= 7)
     or (c.id = 'daily_30' and daily_count >= 30)
     or (c.id = 'collection_all' and distinct_wins >= 11)
  on conflict do nothing;
end;
$$;

-- Inserts one validated result and updates the profile. Returns false when
-- client_id was already applied. Caller must lock the profile row.
create or replace function public._apply_one_result(
  p_user uuid,
  p_client_id text,
  p_game_type text,
  p_difficulty text,
  p_score integer,
  p_time_seconds integer,
  p_won boolean,
  p_played_at timestamptz,
  p_daily_date date
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  prev_level integer;
  xp_gain integer;
  coin_gain integer;
  new_xp integer;
  new_level integer;
  inserted_id bigint;
begin
  if p_client_id is null or char_length(btrim(p_client_id)) < 4
     or char_length(p_client_id) > 64 then
    raise exception 'invalid_client_id';
  end if;
  if not public.is_valid_game(p_game_type) then
    raise exception 'invalid_game';
  end if;

  p_score := least(1000000, greatest(0, coalesce(p_score, 0)));
  p_won := coalesce(p_won, false);
  if p_difficulty is null or char_length(btrim(p_difficulty)) = 0 then
    p_difficulty := 'Medio';
  end if;
  p_difficulty := left(p_difficulty, 20);
  inserted_id := null;
  if p_time_seconds is not null and (p_time_seconds < 0 or p_time_seconds > 86400) then
    p_time_seconds := null;
  end if;
  if p_played_at is null or p_played_at > now() + interval '5 minutes' then
    p_played_at := now();
  end if;
  if p_daily_date is not null
     and (p_daily_date > (now() at time zone 'utc')::date + 1
          or p_daily_date < date '2020-01-01') then
    p_daily_date := null;
  end if;

  insert into public.game_results (
    user_id, client_id, game_type, difficulty, score, time_seconds, won, played_at
  ) values (
    p_user, p_client_id, p_game_type, p_difficulty, p_score, p_time_seconds, p_won, p_played_at
  )
  on conflict (user_id, client_id) do nothing
  returning id into inserted_id;

  if inserted_id is null then
    return false;
  end if;

  select level into prev_level from public.profiles where id = p_user;

  if p_won then
    xp_gain := trunc(p_score * 0.5 + 20)::integer;
    coin_gain := 8 + trunc(p_score / 25.0)::integer;
  else
    xp_gain := 5;
    coin_gain := 2;
  end if;

  new_xp := least(2000000000, (select total_xp from public.profiles where id = p_user) + xp_gain);
  new_level := public.level_for_xp(new_xp);
  if new_level > prev_level then
    coin_gain := coin_gain + (new_level - prev_level) * 5;
  end if;

  update public.profiles
  set total_xp = new_xp,
      level = new_level,
      coins = least(2000000000, coins + coin_gain),
      games_played = games_played + 1,
      games_won = games_won + case when p_won then 1 else 0 end,
      current_streak = case when p_won then current_streak + 1 else 0 end,
      best_streak = case
        when p_won and current_streak + 1 > best_streak then current_streak + 1
        else best_streak
      end,
      updated_at = now()
  where id = p_user;

  if p_won and p_daily_date is not null then
    insert into public.daily_completions (user_id, challenge_date, game_type, score)
    values (p_user, p_daily_date, p_game_type, p_score)
    on conflict (user_id, challenge_date) do nothing;
  end if;

  return true;
end;
$$;

create or replace function public._ensure_profile(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id)
  values (p_user)
  on conflict (id) do nothing;
end;
$$;

create or replace function public.get_my_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  perform public._ensure_profile(uid);
  return public._build_state(uid);
end;
$$;

create or replace function public.submit_game_result(
  p_client_id text,
  p_game_type text,
  p_difficulty text,
  p_score integer,
  p_time_seconds integer,
  p_won boolean,
  p_played_at timestamptz,
  p_daily_date date
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  perform public._ensure_profile(uid);
  perform 1 from public.profiles where id = uid for update;
  perform public._apply_one_result(
    uid, p_client_id, p_game_type, p_difficulty, p_score,
    p_time_seconds, p_won, p_played_at, p_daily_date
  );
  perform public.award_medals(uid);
  return public._build_state(uid);
end;
$$;

create or replace function public._grant_purchase(p_user uuid, p_item text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  cost integer;
  balance integer;
begin
  cost := public.item_price(p_item);
  if cost is null then
    raise exception 'unknown_item';
  end if;
  if exists (
    select 1 from public.purchases
    where user_id = p_user and item_id = p_item
  ) then
    return;
  end if;
  if cost = 0 then
    insert into public.purchases (user_id, item_id)
    values (p_user, p_item)
    on conflict do nothing;
    return;
  end if;

  select coins into balance from public.profiles where id = p_user for update;
  if balance < cost then
    raise exception 'not_enough_coins';
  end if;

  update public.profiles
  set coins = coins - cost,
      updated_at = now()
  where id = p_user;

  insert into public.purchases (user_id, item_id)
  values (p_user, p_item)
  on conflict do nothing;
end;
$$;

create or replace function public.purchase_item(p_item_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  perform public._ensure_profile(uid);
  perform public._grant_purchase(uid, p_item_id);
  return public._build_state(uid);
end;
$$;

create or replace function public.update_username(p_username text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  clean text := left(btrim(coalesce(p_username, '')), 20);
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  if char_length(clean) < 1 then
    raise exception 'invalid_username';
  end if;
  perform public._ensure_profile(uid);
  update public.profiles
  set username = clean,
      updated_at = now()
  where id = uid;
  return public._build_state(uid);
end;
$$;

create or replace function public.equip_avatar(p_item_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  cost integer;
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  if p_item_id is null or p_item_id not like 'avatar_%' then
    raise exception 'invalid_avatar';
  end if;
  cost := public.item_price(p_item_id);
  if cost is null then
    raise exception 'invalid_avatar';
  end if;
  if cost > 0 and not exists (
    select 1 from public.purchases
    where user_id = uid and item_id = p_item_id
  ) then
    raise exception 'not_owned';
  end if;
  perform public._ensure_profile(uid);
  update public.profiles
  set equipped_avatar = p_item_id,
      updated_at = now()
  where id = uid;
  return public._build_state(uid);
end;
$$;

create or replace function public.import_local_history(
  p_username text,
  p_avatar text,
  p_results jsonb,
  p_dailies jsonb,
  p_purchases jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  applied boolean := false;
  rec record;
  daily record;
  clean_name text;
  avatar text;
  result_count integer;
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  perform public._ensure_profile(uid);
  perform 1 from public.profiles where id = uid for update;

  p_results := coalesce(p_results, '[]'::jsonb);
  p_dailies := coalesce(p_dailies, '[]'::jsonb);
  p_purchases := coalesce(p_purchases, '[]'::jsonb);
  if jsonb_typeof(p_results) <> 'array'
     or jsonb_typeof(p_dailies) <> 'array'
     or jsonb_typeof(p_purchases) <> 'array' then
    raise exception 'invalid_history';
  end if;

  result_count := jsonb_array_length(p_results);
  if result_count > 20000 or jsonb_array_length(p_dailies) > 5000
     or jsonb_array_length(p_purchases) > 200 then
    raise exception 'history_too_large';
  end if;

  if (select games_played = 0 and history_imported = false from public.profiles where id = uid) then
    applied := true;
    clean_name := left(btrim(coalesce(p_username, '')), 20);
    if char_length(clean_name) >= 1 then
      update public.profiles set username = clean_name where id = uid;
    end if;

    for rec in
      select *
      from jsonb_to_recordset(p_results) as x(
        client_id text,
        game_type text,
        difficulty text,
        score integer,
        time_seconds integer,
        won boolean,
        played_at timestamptz,
        daily_date date
      )
    loop
      begin
        perform public._apply_one_result(
          uid,
          rec.client_id,
          rec.game_type,
          rec.difficulty,
          rec.score,
          rec.time_seconds,
          rec.won,
          rec.played_at,
          rec.daily_date
        );
      exception
        when others then
          if sqlerrm not in ('invalid_game', 'invalid_client_id') then
            raise;
          end if;
      end;
    end loop;

    for daily in
      select *
      from jsonb_to_recordset(p_dailies) as x(
        challenge_date date,
        game_type text,
        score integer
      )
    loop
      if daily.challenge_date is null then
        continue;
      end if;
      if daily.challenge_date > (now() at time zone 'utc')::date + 1
         or daily.challenge_date < date '2020-01-01' then
        continue;
      end if;
      if not public.is_valid_game(daily.game_type) then
        continue;
      end if;
      insert into public.daily_completions (user_id, challenge_date, game_type, score)
      values (
        uid,
        daily.challenge_date,
        daily.game_type,
        least(1000000, greatest(0, coalesce(daily.score, 0)))
      )
      on conflict (user_id, challenge_date) do nothing;
    end loop;

    for rec in
      select item_id
      from jsonb_array_elements_text(p_purchases) as t(item_id)
    loop
      begin
        perform public._grant_purchase(uid, rec.item_id);
      exception
        when others then
          if sqlerrm not in ('not_enough_coins', 'unknown_item') then
            raise;
          end if;
      end;
    end loop;

    avatar := coalesce(p_avatar, 'avatar_default');
    if avatar like 'avatar_%' and public.item_price(avatar) is not null then
      if public.item_price(avatar) = 0 or exists (
        select 1 from public.purchases where user_id = uid and item_id = avatar
      ) then
        update public.profiles set equipped_avatar = avatar where id = uid;
      end if;
    end if;

    perform public.award_medals(uid);
    update public.profiles
    set history_imported = true,
        updated_at = now()
    where id = uid;
  end if;

  return public._build_state(uid) || jsonb_build_object('applied', applied);
end;
$$;

create or replace function public.get_leaderboard(p_limit integer default 50)
returns table (
  id uuid,
  username text,
  level integer,
  total_xp integer,
  equipped_avatar text,
  gold bigint,
  silver bigint,
  bronze bigint
)
language sql
stable
security definer
set search_path = public
as $$
  select
    p.id,
    p.username,
    p.level,
    p.total_xp,
    p.equipped_avatar,
    count(*) filter (where c.metal = 'gold') as gold,
    count(*) filter (where c.metal = 'silver') as silver,
    count(*) filter (where c.metal = 'bronze') as bronze
  from public.profiles p
  left join public.user_medals m on m.user_id = p.id
  left join public.medal_catalog c on c.id = m.medal_id
  group by p.id
  order by gold desc, silver desc, bronze desc, p.total_xp desc, p.username asc
  limit least(greatest(coalesce(p_limit, 50), 1), 50);
$$;

alter table public.profiles enable row level security;
alter table public.game_results enable row level security;
alter table public.medal_catalog enable row level security;
alter table public.user_medals enable row level security;
alter table public.purchases enable row level security;
alter table public.daily_completions enable row level security;

drop policy if exists "read own profile" on public.profiles;
create policy "read own profile"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id);

drop policy if exists "read own results" on public.game_results;
create policy "read own results"
  on public.game_results for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "read medal catalog" on public.medal_catalog;
create policy "read medal catalog"
  on public.medal_catalog for select
  to anon, authenticated
  using (true);

drop policy if exists "read own medals" on public.user_medals;
create policy "read own medals"
  on public.user_medals for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "read own purchases" on public.purchases;
create policy "read own purchases"
  on public.purchases for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "read own dailies" on public.daily_completions;
create policy "read own dailies"
  on public.daily_completions for select
  to authenticated
  using (auth.uid() = user_id);

revoke all on function public.level_for_xp(integer) from public, anon, authenticated;
revoke all on function public.item_price(text) from public, anon, authenticated;
revoke all on function public.is_valid_game(text) from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public._build_state(uuid) from public, anon, authenticated;
revoke all on function public.award_medals(uuid) from public, anon, authenticated;
revoke all on function public._apply_one_result(uuid, text, text, text, integer, integer, boolean, timestamptz, date) from public, anon, authenticated;
revoke all on function public._ensure_profile(uuid) from public, anon, authenticated;
revoke all on function public._grant_purchase(uuid, text) from public, anon, authenticated;

grant execute on function public.get_my_state() to authenticated;
grant execute on function public.submit_game_result(text, text, text, integer, integer, boolean, timestamptz, date) to authenticated;
grant execute on function public.purchase_item(text) to authenticated;
grant execute on function public.update_username(text) to authenticated;
grant execute on function public.equip_avatar(text) to authenticated;
grant execute on function public.import_local_history(text, text, jsonb, jsonb, jsonb) to authenticated;
grant execute on function public.get_leaderboard(integer) to authenticated;
