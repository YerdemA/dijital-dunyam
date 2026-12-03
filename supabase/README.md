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

## E-mail (SMTP, confirmation, password reset)

- SMTP is the developer's Gmail (app password), entered only in the dashboard
  (Authentication → Emails → SMTP Settings: `smtp.gmail.com`, port 465,
  sender name `Şebbo`). Gmail sends at most ~500 mails a day: enough for a
  small user base; move to Resend/Brevo with a domain when it grows.
- Confirmations are on and both mails carry a 6-digit code
  (`templates/confirmation.html`, `templates/recovery.html`); the app has
  no deep links. Subjects and templates live in `config.jsonc` → `auth.email`
  and reach the hosted project with `npx supabase config push` (check its
  diff: it must not touch the SMTP settings).
