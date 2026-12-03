create table if not exists public.artist_listener_activity (
  channel_id text not null check (char_length(btrim(channel_id)) between 1 and 128),
  user_id uuid not null references auth.users(id) on delete cascade,
  last_listened_at timestamptz not null default now(),
  primary key (channel_id, user_id)
);

create index if not exists artist_listener_activity_recent_idx
  on public.artist_listener_activity (channel_id, last_listened_at desc);

alter table public.artist_listener_activity enable row level security;
revoke all on table public.artist_listener_activity from anon, authenticated;
grant usage on schema public to authenticated;

create or replace function public.record_artist_listen(p_channel_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_channel_id text := btrim(p_channel_id);
begin
  if v_user_id is null then
    raise exception using errcode = '28000', message = 'Authentication required';
  end if;

  if v_channel_id is null or char_length(v_channel_id) not between 1 and 128 then
    raise exception using errcode = '22023', message = 'A valid artist channel ID is required';
  end if;

  insert into public.artist_listener_activity (channel_id, user_id, last_listened_at)
  values (v_channel_id, v_user_id, now())
  on conflict (channel_id, user_id)
  do update set last_listened_at = excluded.last_listened_at;
end;
$function$;

create or replace function public.get_artist_monthly_listeners(p_channel_id text)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_channel_id text := btrim(p_channel_id);
begin
  if v_user_id is null then
    raise exception using errcode = '28000', message = 'Authentication required';
  end if;

  if v_channel_id is null or char_length(v_channel_id) not between 1 and 128 then
    raise exception using errcode = '22023', message = 'A valid artist channel ID is required';
  end if;

  return (
    select count(*)
    from public.artist_listener_activity
    where channel_id = v_channel_id
      and last_listened_at >= now() - interval '30 days'
  );
end;
$function$;

revoke all on function public.record_artist_listen(text) from public, anon, authenticated;
revoke all on function public.get_artist_monthly_listeners(text) from public, anon, authenticated;
grant execute on function public.record_artist_listen(text) to authenticated;
grant execute on function public.get_artist_monthly_listeners(text) to authenticated;

notify pgrst, 'reload schema';
