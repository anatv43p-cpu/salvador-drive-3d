-- Salvador Drive 3D — multiplayer (Supabase)
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em Run.

create extension if not exists pgcrypto;

-- Salas privadas (Jefferson + Érica, código tipo BARRA-1234)
create table if not exists public.game_rooms (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  created_at timestamptz not null default now(),
  last_activity_at timestamptz not null default now()
);

-- Jogadores dentro da sala (posição atualizada em tempo real)
create table if not exists public.game_players (
  id uuid primary key default gen_random_uuid(),
  room_code text not null references public.game_rooms(code) on delete cascade,
  name text not null,
  outfit text not null default 'rua',
  x double precision not null default 0,
  y double precision not null default 0,
  z double precision not null default 0,
  heading double precision not null default 0,
  state text not null default 'pe', -- pe, carro, moto, patinete, sentado
  vehicle text,
  updated_at timestamptz not null default now()
);

create index if not exists game_players_room_idx on public.game_players(room_code);
create index if not exists game_players_updated_idx on public.game_players(updated_at);

-- Mensagens de conversa (balãozinho)
create table if not exists public.game_messages (
  id uuid primary key default gen_random_uuid(),
  room_code text not null references public.game_rooms(code) on delete cascade,
  player_id uuid references public.game_players(id) on delete set null,
  player_name text not null,
  text text not null check (char_length(text) <= 200),
  created_at timestamptz not null default now()
);

create index if not exists game_messages_room_idx on public.game_messages(room_code, created_at desc);

-- Segurança: leitura/escrita pública só nestas tabelas do jogo (sem dados pessoais)
alter table public.game_rooms enable row level security;
alter table public.game_players enable row level security;
alter table public.game_messages enable row level security;

drop policy if exists "rooms public" on public.game_rooms;
create policy "rooms public" on public.game_rooms for all using (true) with check (true);

drop policy if exists "players public" on public.game_players;
create policy "players public" on public.game_players for all using (true) with check (true);

drop policy if exists "messages public" on public.game_messages;
create policy "messages public" on public.game_messages for all using (true) with check (true);

-- Tempo real
alter publication supabase_realtime add table public.game_players;
alter publication supabase_realtime add table public.game_messages;

-- ============================================================
-- Conta rápida do jogador (usuário + senha, carteira guardada)
-- Mesmo conteúdo de supabase-contas.sql — rodar uma vez no SQL Editor.
-- ============================================================
-- Salvador Drive 3D — conta rápida do jogador (usuário + senha)
-- Cole este arquivo inteiro no SQL Editor do Supabase do jogo e clique em Run.
-- É seguro rodar de novo: não apaga contas nem dinheiro já guardado.
--
-- Como funciona: a senha nunca fica em texto puro — só o hash bcrypt
-- (pgcrypto). O jogo (cliente) só chama as funções sd3d_* abaixo com a
-- chave publicável; as tabelas ficam fechadas por RLS, sem leitura direta.
-- Login devolve um token de sessão aleatório; no banco fica só o hash
-- dele, com validade de 90 dias. Dinheiro é fictício, do jogo.
-- Recuperação de senha: e-mail opcional (link do Supabase Auth) e código
-- de recuperação mostrado uma única vez na criação (no banco só o hash
-- dele). Trocar a senha nunca apaga carteira, tesouros nem arma, e a
-- senha antiga nunca é mostrada. No painel do Supabase, em
-- Authentication > URL Configuration, deixa a URL do jogo (Vercel) como
-- Site URL / Redirect URL p/ o link do e-mail voltar pro jogo.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.sd3d_accounts (
  id uuid primary key default gen_random_uuid(),
  username text unique not null
    check (username ~ '^[a-z0-9_.-]{3,16}$'),
  display_name text not null,
  pass_hash text not null,
  wallet integer not null default 60 check (wallet >= 0 and wallet <= 999999),
  treasures integer not null default 0 check (treasures >= 0 and treasures <= 999),
  weapon_has boolean not null default false,
  weapon_legal boolean not null default false,
  weapon_ammo integer not null default 0 check (weapon_ammo >= 0 and weapon_ammo <= 999),
  email text,
  recovery_hash text,
  recovery_attempts integer not null default 0,
  recovery_locked_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.sd3d_sessions (
  token_hash text primary key,
  account_id uuid not null references public.sd3d_accounts(id) on delete cascade,
  expires_at timestamptz not null default (now() + interval '90 days'),
  created_at timestamptz not null default now()
);

alter table public.sd3d_accounts add column if not exists email text;
alter table public.sd3d_accounts add column if not exists recovery_hash text;
alter table public.sd3d_accounts add column if not exists recovery_attempts integer not null default 0;
alter table public.sd3d_accounts add column if not exists recovery_locked_until timestamptz;
create unique index if not exists sd3d_accounts_email_idx
  on public.sd3d_accounts (lower(email)) where email is not null;

create index if not exists sd3d_sessions_account_idx
  on public.sd3d_sessions(account_id);

-- Tabelas fechadas: ninguém lê/escreve direto com a chave publicável.
alter table public.sd3d_accounts enable row level security;
alter table public.sd3d_sessions enable row level security;
revoke all on public.sd3d_accounts from anon, authenticated;
revoke all on public.sd3d_sessions from anon, authenticated;

create or replace function public.sd3d_profile(a public.sd3d_accounts, p_token text)
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'ok', true,
    'token', p_token,
    'username', a.username,
    'display_name', a.display_name,
    'wallet', a.wallet,
    'treasures', a.treasures,
    'weapon_has', a.weapon_has,
    'weapon_legal', a.weapon_legal,
    'weapon_ammo', a.weapon_ammo
  );
$$;

create or replace function public.sd3d_new_session(p_account_id uuid)
returns text
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_token text;
begin
  delete from public.sd3d_sessions where expires_at < now();
  v_token := encode(gen_random_bytes(32), 'hex');
  insert into public.sd3d_sessions (token_hash, account_id)
  values (encode(digest(v_token, 'sha256'), 'hex'), p_account_id);
  return v_token;
end;
$$;

create or replace function public.sd3d_make_recovery_code()
returns text
language sql
volatile
set search_path = public, extensions
as $$
  select upper(substr(encode(gen_random_bytes(9), 'hex'), 1, 4)) || '-' ||
         upper(substr(encode(gen_random_bytes(9), 'hex'), 1, 4)) || '-' ||
         upper(substr(encode(gen_random_bytes(9), 'hex'), 1, 4));
$$;

create or replace function public.sd3d_norm_code(p_code text)
returns text
language sql
immutable
as $$
  select upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
$$;

-- assinatura antiga sem e-mail sai p/ não confundir o PostgREST
drop function if exists public.sd3d_register(text, text, integer, integer, boolean, boolean, integer);

create or replace function public.sd3d_register(
  p_username text,
  p_password text,
  p_wallet integer default 60,
  p_treasures integer default 0,
  p_weapon_has boolean default false,
  p_weapon_legal boolean default false,
  p_weapon_ammo integer default 0,
  p_email text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_user text := lower(trim(coalesce(p_username, '')));
  v_email text := nullif(lower(trim(coalesce(p_email, ''))), '');
  v_acc public.sd3d_accounts;
  v_token text;
  v_code text;
begin
  if v_user !~ '^[a-z0-9_.-]{3,16}$' then
    return jsonb_build_object('ok', false, 'error', 'usuario_invalido');
  end if;
  if p_password is null or length(p_password) < 6 then
    return jsonb_build_object('ok', false, 'error', 'senha_curta');
  end if;
  if v_email is not null and v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return jsonb_build_object('ok', false, 'error', 'email_invalido');
  end if;
  if exists (select 1 from public.sd3d_accounts where username = v_user) then
    return jsonb_build_object('ok', false, 'error', 'usuario_existe');
  end if;
  if v_email is not null and exists (
    select 1 from public.sd3d_accounts where lower(email) = v_email) then
    return jsonb_build_object('ok', false, 'error', 'email_existe');
  end if;
  v_code := public.sd3d_make_recovery_code();
  begin
    insert into public.sd3d_accounts
      (username, display_name, pass_hash, wallet, treasures,
       weapon_has, weapon_legal, weapon_ammo, email, recovery_hash)
    values
      (v_user, trim(p_username),
       crypt(p_password, gen_salt('bf', 10)),
       least(greatest(coalesce(p_wallet, 60), 0), 999999),
       least(greatest(coalesce(p_treasures, 0), 0), 999),
       coalesce(p_weapon_has, false),
       coalesce(p_weapon_legal, false),
       least(greatest(coalesce(p_weapon_ammo, 0), 0), 999),
       v_email,
       crypt(public.sd3d_norm_code(v_code), gen_salt('bf', 10)))
    returning * into v_acc;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'usuario_existe');
  end;
  v_token := public.sd3d_new_session(v_acc.id);
  -- recovery_code só nesta resposta, uma única vez
  return public.sd3d_profile(v_acc, v_token)
    || jsonb_build_object('recovery_code', v_code);
end;
$$;

create or replace function public.sd3d_login(p_username text, p_password text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_user text := lower(trim(coalesce(p_username, '')));
  v_acc public.sd3d_accounts;
  v_token text;
begin
  select * into v_acc from public.sd3d_accounts where username = v_user;
  if not found
     or v_acc.pass_hash <> crypt(coalesce(p_password, ''), v_acc.pass_hash) then
    return jsonb_build_object('ok', false, 'error', 'credenciais');
  end if;
  v_token := public.sd3d_new_session(v_acc.id);
  return public.sd3d_profile(v_acc, v_token);
end;
$$;

create or replace function public.sd3d_load(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_acc public.sd3d_accounts;
begin
  select a.* into v_acc
  from public.sd3d_sessions s
  join public.sd3d_accounts a on a.id = s.account_id
  where s.token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex')
    and s.expires_at > now();
  if not found then
    return jsonb_build_object('ok', false, 'error', 'sessao');
  end if;
  return public.sd3d_profile(v_acc, p_token);
end;
$$;

create or replace function public.sd3d_save(
  p_token text,
  p_wallet integer,
  p_treasures integer,
  p_weapon_has boolean,
  p_weapon_legal boolean,
  p_weapon_ammo integer
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid;
begin
  select account_id into v_id
  from public.sd3d_sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex')
    and expires_at > now();
  if not found then
    return jsonb_build_object('ok', false, 'error', 'sessao');
  end if;
  update public.sd3d_accounts set
    wallet = least(greatest(coalesce(p_wallet, wallet), 0), 999999),
    treasures = least(greatest(coalesce(p_treasures, treasures), 0), 999),
    weapon_has = coalesce(p_weapon_has, weapon_has),
    weapon_legal = coalesce(p_weapon_legal, weapon_legal),
    weapon_ammo = least(greatest(coalesce(p_weapon_ammo, weapon_ammo), 0), 999),
    updated_at = now()
  where id = v_id;
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.sd3d_logout(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  delete from public.sd3d_sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.sd3d_recover(
  p_username text, p_recovery_code text, p_new_password text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_user text := lower(trim(coalesce(p_username, '')));
  v_acc public.sd3d_accounts;
  v_token text;
  v_code text;
begin
  if p_new_password is null or length(p_new_password) < 6 then
    return jsonb_build_object('ok', false, 'error', 'senha_curta');
  end if;
  select * into v_acc from public.sd3d_accounts where username = v_user;
  if not found or v_acc.recovery_hash is null then
    return jsonb_build_object('ok', false, 'error', 'credenciais');
  end if;
  if v_acc.recovery_locked_until is not null
     and v_acc.recovery_locked_until > now() then
    return jsonb_build_object('ok', false, 'error', 'bloqueado');
  end if;
  if v_acc.recovery_hash <>
     crypt(public.sd3d_norm_code(p_recovery_code), v_acc.recovery_hash) then
    update public.sd3d_accounts set
      recovery_attempts = recovery_attempts + 1,
      recovery_locked_until = case when recovery_attempts + 1 >= 8
        then now() + interval '15 minutes' else recovery_locked_until end
    where id = v_acc.id;
    return jsonb_build_object('ok', false, 'error', 'credenciais');
  end if;
  v_code := public.sd3d_make_recovery_code();
  update public.sd3d_accounts set
    pass_hash = crypt(p_new_password, gen_salt('bf', 10)),
    recovery_hash = crypt(public.sd3d_norm_code(v_code), gen_salt('bf', 10)),
    recovery_attempts = 0, recovery_locked_until = null,
    updated_at = now()
  where id = v_acc.id
  returning * into v_acc;
  delete from public.sd3d_sessions where account_id = v_acc.id;
  v_token := public.sd3d_new_session(v_acc.id);
  return public.sd3d_profile(v_acc, v_token)
    || jsonb_build_object('recovery_code', v_code);
end;
$$;

-- Volta do link do e-mail (Supabase Auth): o JWT da recuperação prova o
-- e-mail; aqui só troca a senha da conta do jogo com esse e-mail.
create or replace function public.sd3d_recover_email(p_new_password text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  v_acc public.sd3d_accounts;
  v_token text;
  v_code text;
begin
  if v_email = '' then
    return jsonb_build_object('ok', false, 'error', 'sem_email');
  end if;
  if p_new_password is null or length(p_new_password) < 6 then
    return jsonb_build_object('ok', false, 'error', 'senha_curta');
  end if;
  select * into v_acc from public.sd3d_accounts
  where lower(email) = v_email;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'sem_conta');
  end if;
  v_code := public.sd3d_make_recovery_code();
  update public.sd3d_accounts set
    pass_hash = crypt(p_new_password, gen_salt('bf', 10)),
    recovery_hash = crypt(public.sd3d_norm_code(v_code), gen_salt('bf', 10)),
    recovery_attempts = 0, recovery_locked_until = null,
    updated_at = now()
  where id = v_acc.id
  returning * into v_acc;
  delete from public.sd3d_sessions where account_id = v_acc.id;
  v_token := public.sd3d_new_session(v_acc.id);
  return public.sd3d_profile(v_acc, v_token)
    || jsonb_build_object('recovery_code', v_code);
end;
$$;

-- Logado, gerar código novo (o antigo deixa de valer), mostrado uma vez.
create or replace function public.sd3d_new_recovery_code(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid;
  v_code text;
begin
  select account_id into v_id
  from public.sd3d_sessions
  where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex')
    and expires_at > now();
  if not found then
    return jsonb_build_object('ok', false, 'error', 'sessao');
  end if;
  v_code := public.sd3d_make_recovery_code();
  update public.sd3d_accounts set
    recovery_hash = crypt(public.sd3d_norm_code(v_code), gen_salt('bf', 10)),
    recovery_attempts = 0, recovery_locked_until = null,
    updated_at = now()
  where id = v_id;
  return jsonb_build_object('ok', true, 'recovery_code', v_code);
end;
$$;

-- O jogo só pode chamar as funções; as tabelas continuam fechadas.
revoke all on function public.sd3d_profile(public.sd3d_accounts, text) from public, anon, authenticated;
revoke all on function public.sd3d_new_session(uuid) from public, anon, authenticated;
revoke all on function public.sd3d_make_recovery_code() from public, anon, authenticated;
revoke all on function public.sd3d_norm_code(text) from public, anon, authenticated;
grant execute on function public.sd3d_register(text, text, integer, integer, boolean, boolean, integer, text) to anon, authenticated;
grant execute on function public.sd3d_recover(text, text, text) to anon, authenticated;
grant execute on function public.sd3d_recover_email(text) to anon, authenticated;
grant execute on function public.sd3d_new_recovery_code(text) to anon, authenticated;
grant execute on function public.sd3d_login(text, text) to anon, authenticated;
grant execute on function public.sd3d_load(text) to anon, authenticated;
grant execute on function public.sd3d_save(text, integer, integer, boolean, boolean, integer) to anon, authenticated;
grant execute on function public.sd3d_logout(text) to anon, authenticated;
