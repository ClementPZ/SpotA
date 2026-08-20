-- 0011, an index that matches the feed's actual query.
--
-- 0001 created spots (group_id, prompt_id), which no screen asks for. The
-- feed filters on group_id and sorts on created_at desc (feed.dart,
-- _fetchPage), so Postgres had to sort every one of the group's rows on each
-- page. This index returns them already ordered.
create index if not exists spots_group_created_idx
  on spots (group_id, created_at desc);

-- The distinctions read every non-free spot ordered oldest first
-- (rankings.dart, fetchFirstSpotIds), a partial index so free spots stay out
-- of it.
create index if not exists spots_prompt_created_idx
  on spots (prompt_id, created_at)
  where prompt_id is not null;

-- The old index stays in place, harmless, and dropping it is not worth a
-- migration.
