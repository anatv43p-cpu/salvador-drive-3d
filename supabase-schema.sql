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
