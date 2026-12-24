-- Database for the play data sent by autoload/telemetry.gd (Supabase / Postgres).
-- Run it once in a new project; running it again changes nothing that is stored.
-- The tables live in a schema that the API doesn't show. From outside, the only thing the
-- game's public key can do is call ingest_events(), which adds rows and reads nothing back.

create schema if not exists telemetry;
revoke all on schema telemetry from public;

create table if not exists telemetry.events (
  session text not null,
  seq integer not null,
  player text not null,
  build text not null,
  name text not null,
  level text not null,
  at timestamptz not null,
  received_at timestamptz not null default now(),
  data jsonb not null,
  primary key (session, seq)
);
create index if not exists events_name_level on telemetry.events (name, level);
alter table telemetry.events enable row level security;

-- Anyone who finds the key could send junk, so there are limits: per call, per row, and on the
-- whole table (the free plan has 500 MB). Rows it already has are skipped: the game sends the
-- same ones again when it doesn't know if they arrived.
create or replace function public.ingest_events(events jsonb) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if jsonb_typeof(events) is distinct from 'array' or jsonb_array_length(events) > 100
      or octet_length(events::text) > 200000 then
    raise exception 'invalid batch' using errcode = '22023';
  end if;
  if pg_total_relation_size('telemetry.events') > 350 * 1024 * 1024 then
    return;
  end if;
  insert into telemetry.events (session, seq, player, build, name, level, at, data)
  select left(e->>'session', 40), (e->>'seq')::numeric::integer, left(e->>'player', 40), left(e->>'build', 40),
    left(e->>'name', 40), left(e->>'level', 60), to_timestamp((e->>'at')::double precision), e->'data'
  from jsonb_array_elements(events) e
  where octet_length((e->'data')::text) < 4000
  on conflict do nothing;
end $$;

-- Questions we want answered.

-- Each time someone played a level: how it ended (null = closed the page or crashed there).
create or replace view telemetry.runs as
select player, session, build, level, at as started,
  finish.data->>'how' as how, (last.data->>'time')::numeric as seconds,
  coalesce((last.data->'counts'->>'deaths')::numeric::integer, 0) as deaths,
  (last.data->>'fps')::numeric as fps, (last.data->>'slow_frames')::numeric::integer as slow_frames,
  (last.data->>'x')::numeric::integer as x, (last.data->>'y')::numeric::integer as y, last.data->'counts' as counts,
  (start.data->>'tuned')::boolean as tuned
from telemetry.events start
cross join lateral (
  select coalesce(min(seq), 2147483647) as seq from telemetry.events n
  where n.session = start.session and n.seq > start.seq and n.name = 'level_start') next
left join lateral (
  select data from telemetry.events e where e.session = start.session and e.name = 'level_end'
    and e.seq > start.seq and e.seq < next.seq limit 1) finish on true
left join lateral (
  select data from telemetry.events e where e.session = start.session and e.data ? 'time'
    and e.level = start.level and e.seq > start.seq and e.seq < next.seq order by e.seq desc limit 1) last on true
where start.name = 'level_start';

create or replace view telemetry.deaths as
select level, data->>'cause' as cause, (data->>'x')::numeric::integer / 16 as tile_x, (data->>'y')::numeric::integer / 16 as tile_y,
  count(*) as deaths, count(distinct player) as players
from telemetry.events where name = 'death' group by 1, 2, 3, 4 order by deaths desc;

create or replace view telemetry.problems as
select e.at, e.build, e.name, coalesce(e.data->>'in_level', e.level) as level, e.data,
  s.data->>'system' as system, s.data->>'browser' as browser
from telemetry.events e
left join telemetry.events s on s.session = e.session and s.name = 'session_start'
where e.name in ('error', 'crash') order by e.at desc;
