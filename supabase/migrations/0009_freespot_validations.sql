-- SpotA, free spotting + validation entre pairs
-- Free spotting: capture libre hors prompt du jour -> prompt_id devient
-- nullable. Les NULL sont distincts pour l'unicite (player_id, prompt_id),
-- donc un joueur peut poster plusieurs free spots, et toujours un seul spot
-- par prompt du jour.
alter table spots alter column prompt_id drop not null;

-- Validation par les pairs: "est-ce bien le spot du jour ?". Un vote par
-- joueur et par spot (PK composite). Visible par toute la crew (compteur),
-- chacun ne cree/retire que son propre vote.
create table if not exists validations (
  spot_id uuid not null references spots(id) on delete cascade,
  voter_id uuid not null references players(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (spot_id, voter_id)
);

alter table validations enable row level security;

create policy validations_select_group on validations
  for select to authenticated
  using (
    spot_id in (
      select s.id from spots s where s.group_id = public.current_group_id()
    )
  );

create policy validations_insert_own on validations
  for insert to authenticated
  with check (voter_id = auth.uid());

create policy validations_delete_own on validations
  for delete to authenticated
  using (voter_id = auth.uid());
