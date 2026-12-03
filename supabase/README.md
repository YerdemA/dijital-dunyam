# Supabase (Faz 6)

Optional account: cloud copy of the device database for sync between
devices. The app works fully offline without it.

- Project: `dijital-dunyam` (ref `msfgtvggnmaydusudvmi`, eu-central-1).
- Schema: `migrations/` — the single source of truth for the cloud. Never
  edit the database by hand in the dashboard; add a new migration instead.
- Design: see the header of `migrations/20261203120000_initial_schema.sql`
  (same tables/columns as the device, RLS `user_id = auth.uid()`,
  `server_updated_at` for pulls, newer `updated_at` wins).
- Covers: private Storage bucket `covers`, objects under `<user id>/<file>`.

## Secrets

- `env.json` (repo root, gitignored): `SUPABASE_URL`,
  `SUPABASE_PUBLISHABLE_KEY` — copy `env.example.json`. Values: dashboard →
  Project Settings → API keys (or `npx supabase projects api-keys`).
- `supabase/.secrets` (gitignored): `SUPABASE_DB_PASSWORD`, needed by
  `db push` / `link`.

## Commands

```bash
npx supabase login                       # once, in your own terminal
npx supabase link --project-ref msfgtvggnmaydusudvmi
npx supabase migration new <name>        # then write the SQL
npx supabase db push --remote --dry-run  # check
npx supabase db push --remote            # apply
npx supabase db lint --remote
```

A device-schema change (Drift `schemaVersion`) that touches a synced table
needs a matching cloud migration in the same commit.
