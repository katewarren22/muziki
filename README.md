# MUZIKI.COM

MUZIKI.COM is a standalone music web app with Supabase authentication and personal playlists.

## Configure Supabase

1. Create a Supabase project and enable email/password sign-in under **Authentication → Providers**.
2. In **Project Settings → API**, copy the project URL and the publishable (anon) key. In `index.html`, replace `YOUR_SUPABASE_URL` and `YOUR_SUPABASE_ANON_KEY` with those values. The publishable key is intended for browser use; never put a service-role key in this app.
3. In the Supabase SQL Editor, run:

```sql
create table public.playlists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  tracks jsonb not null default '[]'::jsonb check (jsonb_typeof(tracks) = 'array'),
  created_at timestamptz not null default now()
);

alter table public.playlists enable row level security;

grant select, insert, update on public.playlists to authenticated;

create policy "Users can view their own playlists"
  on public.playlists for select to authenticated
  using (auth.uid() = user_id);

create policy "Users can create their own playlists"
  on public.playlists for insert to authenticated
  with check (auth.uid() = user_id);

create policy "Users can update their own playlists"
  on public.playlists for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
```

4. Configure the site's URL and allowed redirect URLs under **Authentication → URL Configuration**. For local testing, serve the repository with a local web server and add its URL (for example, `http://localhost:8000`) to the allowed URLs. On Windows, run `py -m http.server 8000` from the repository folder and open `http://localhost:8000`; do not open `index.html` directly as a `file://` URL because YouTube blocks embedded playback without an HTTP referrer.

Users must sign in before the app is shown. Playlists are stored in Supabase and protected by row-level security so a user can only access their own playlists. Search, playback, lyrics, and playlist features also require an internet connection.

The app automatically creates a **Liked Songs** playlist for each signed-in user. Liking or unliking a song updates that playlist, and the selection is preserved across sessions.

## Monthly artist listeners

Run [`artist_monthly_listeners.sql`](./artist_monthly_listeners.sql) in the Supabase SQL Editor to enable Muziki's own listener counts. The app records a listener when a signed-in user starts playback. Each account counts once per YouTube artist channel in a rolling 30-day window; replaying updates the activity date without increasing the count. The activity table is not directly readable by app users—the count is returned by a restricted database function.
