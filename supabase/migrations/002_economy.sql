-- Economy for the level path: star chests and coin spending (boosters,
-- life refills). Coins stay server-authoritative: clients only queue these
-- calls and the server applies them idempotently.

-- The arcade games added with the level path were missing here, so their
-- results were rejected on sync.
create or replace function public.is_valid_game(p_game text)
returns boolean
language sql
immutable
as $$
  select p_game in (
    'tic_tac_toe', 'memory', 'slide_puzzle', 'pattern', 'sudoku',
    'color_match', '2048', 'breakout', 'minesweeper', 'hangman', 'tetris',
    'gems', 'space', 'snake', 'stack'
  );
$$;

create table if not exists public.chest_claims (
  user_id uuid not null references public.profiles (id) on delete cascade,
  chest_id text not null,
  coins integer not null,
  claimed_at timestamptz not null default now(),
  primary key (user_id, chest_id)
);

create table if not exists public.coin_spends (
  user_id uuid not null references public.profiles (id) on delete cascade,
  client_id text not null,
  amount integer not null,
  reason text not null,
  spent_at timestamptz not null default now(),
  primary key (user_id, client_id)
);

alter table public.chest_claims enable row level security;
alter table public.coin_spends enable row level security;

drop policy if exists chest_claims_select_own on public.chest_claims;
create policy chest_claims_select_own on public.chest_claims
  for select using (auth.uid() = user_id);

drop policy if exists coin_spends_select_own on public.coin_spends;
create policy coin_spends_select_own on public.coin_spends
  for select using (auth.uid() = user_id);

-- Chest ids look like '<game>_c<chapter 0-4>_t<tier 1-3>'. Each chest pays a
-- fixed amount and can be claimed once per account, which bounds the total
-- coins obtainable from chests.
create or replace function public.chest_reward(p_chest_id text)
returns integer
language sql
immutable
as $$
  select case
    when p_chest_id !~ '^[a-z0-9_]+_c[0-4]_t[1-3]$' then null
    when not public.is_valid_game(regexp_replace(p_chest_id, '_c[0-4]_t[1-3]$', '')) then null
    when right(p_chest_id, 2) = 't1' then 30
    when right(p_chest_id, 2) = 't2' then 50
    else 100
  end;
$$;

create or replace function public.claim_chest(p_chest_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  reward integer;
  inserted integer;
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  reward := public.chest_reward(p_chest_id);
  if reward is null then
    raise exception 'unknown_item';
  end if;
  perform public._ensure_profile(uid);

  insert into public.chest_claims (user_id, chest_id, coins)
  values (uid, p_chest_id, reward)
  on conflict do nothing;
  get diagnostics inserted = row_count;

  if inserted > 0 then
    update public.profiles
    set coins = least(2000000000, coins + reward),
        updated_at = now()
    where id = uid;
  end if;
  return public._build_state(uid);
end;
$$;

create or replace function public.spend_coins(
  p_client_id text,
  p_amount integer,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  balance integer;
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  if p_amount is null or p_amount < 1 or p_amount > 10000 then
    raise exception 'invalid_amount';
  end if;
  if p_reason is null or p_reason !~ '^(booster|lives):[a-z0-9_]{1,40}$' then
    raise exception 'unknown_item';
  end if;
  perform public._ensure_profile(uid);

  if exists (
    select 1 from public.coin_spends
    where user_id = uid and client_id = p_client_id
  ) then
    return public._build_state(uid);
  end if;

  select coins into balance from public.profiles where id = uid for update;
  if balance < p_amount then
    raise exception 'not_enough_coins';
  end if;

  update public.profiles
  set coins = coins - p_amount,
      updated_at = now()
  where id = uid;

  insert into public.coin_spends (user_id, client_id, amount, reason)
  values (uid, p_client_id, p_amount, p_reason);

  return public._build_state(uid);
end;
$$;

revoke all on function public.claim_chest(text) from public, anon;
revoke all on function public.spend_coins(text, integer, text) from public, anon;
grant execute on function public.claim_chest(text) to authenticated;
grant execute on function public.spend_coins(text, integer, text) to authenticated;
