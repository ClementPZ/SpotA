-- SpotA, schema initial (tables coeur)
-- Tables: groups, players, prompts, spots
-- Reference: SPEC.md section 5

create table if not exists groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique,
  created_at timestamptz not null default now()
);

-- 1 player par device via auth anonyme (id = auth.users.id)
create table if not exists players (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  group_id uuid references groups(id) on delete set null,
  streak_count int not null default 0,
  created_at timestamptz not null default now()
);

-- 1 ligne par jour, remplie a la main
create table if not exists prompts (
  id uuid primary key default gen_random_uuid(),
  date date not null unique,
  text text not null
);

create table if not exists spots (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references players(id) on delete cascade,
  group_id uuid not null references groups(id) on delete cascade,
  prompt_id uuid not null references prompts(id) on delete cascade,
  photo_url text not null,
  created_at timestamptz not null default now(),
  -- un seul spot par joueur par jour
  unique (player_id, prompt_id)
);

-- acces feed: spots d'un groupe pour un prompt donne
create index if not exists spots_group_prompt_idx on spots (group_id, prompt_id);
