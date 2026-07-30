-- SpotA, upvote du meilleur spot du jour
--
-- Un joueur ne dispose que d'UN upvote par prompt: il doit choisir son
-- meilleur spot de la journee, ce qui donne du poids au vote (sinon l'upvote
-- ferait doublon avec la validation et le favori).
--
-- prompt_id est duplique ici (il est deja porte par spots) dans le seul but de
-- supporter la contrainte unique (voter_id, prompt_id). Il est NOT NULL, donc
-- les free spots (prompt_id null sur spots) ne sont pas upvotables: ils ne
-- concourent pas au meilleur spot d'un defi qui n'existe pas.
create table if not exists upvotes (
  spot_id uuid not null references spots(id) on delete cascade,
  voter_id uuid not null references players(id) on delete cascade,
  prompt_id uuid not null references prompts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (spot_id, voter_id),
  unique (voter_id, prompt_id)
);

alter table upvotes enable row level security;

-- Compteur visible par toute la communaute, chacun ne gere que son propre vote.
create policy upvotes_select_group on upvotes
  for select to authenticated
  using (
    spot_id in (
      select s.id from spots s where s.group_id = public.current_group_id()
    )
  );

create policy upvotes_insert_own on upvotes
  for insert to authenticated
  with check (voter_id = auth.uid());

create policy upvotes_delete_own on upvotes
  for delete to authenticated
  using (voter_id = auth.uid());

-- Poser (ou deplacer) son upvote du jour. Comme le vote est unique par prompt,
-- voter pour un spot doit retirer le vote precedent sur ce meme prompt. Fait
-- ici en une transaction, pour ne jamais laisser le joueur sans vote si la
-- seconde requete echouait.
-- security invoker: les policies ci-dessus s'appliquent normalement.
create or replace function public.set_upvote(p_spot_id uuid)
returns void
language plpgsql
security invoker
as $$
declare
  v_prompt_id uuid;
begin
  select prompt_id into v_prompt_id from spots where id = p_spot_id;
  if v_prompt_id is null then
    raise exception 'This spot has no prompt and cannot be upvoted.';
  end if;

  delete from upvotes
   where voter_id = auth.uid()
     and prompt_id = v_prompt_id;

  insert into upvotes (spot_id, voter_id, prompt_id)
  values (p_spot_id, auth.uid(), v_prompt_id);
end;
$$;
