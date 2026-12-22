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

RLS and quota checks (`tests/rls_check.sql`; one block that always ends in an
error, so its two test users and their rows are rolled back; no Docker):

```bash
npx supabase db query --remote --yes -f supabase/tests/rls_check.sql
```

Limits (`migrations/20261205150000_quotas_realtime.sql`): 100 000 rows and
3 000 cover images per account; over them, uploads fail and the app shows
"cloud space full". Synced tables are in the `supabase_realtime`
publication so other devices pull right away.

A device-schema change (Drift `schemaVersion`) that touches a synced table
needs a matching cloud migration in the same commit.

## Shared projects

Joining needs only a code: a device without an account starts an anonymous
Supabase Auth session (enable it with `npx supabase config push`).
`migrations/20261218150000_projects.sql` holds the tables and roles;
`migrations/20261222120000_projects_hardening.sql` closes its gaps (who may
renew codes, whose name a record carries, account deletion, the change log).
Codes are stored only as hashes. Readers read, editors write, the owner also
renews codes.

`test/e2e/projects_cloud_test.dart` runs three devices against a real
backend. It creates users and rows, so use a local one only:

```bash
npx supabase start
flutter test test/e2e --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=<local key>
```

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

## Google sign-in

- Google Cloud project with an OAuth consent screen (External, basic scopes
  only) and two kinds of OAuth clients:
  - **Web application**: redirect URI
    `https://<project-ref>.supabase.co/auth/v1/callback`. Its client id and
    secret go to the dashboard only (Authentication → Sign In / Providers →
    Google); `config.jsonc` does not declare the provider, so `config push`
    never touches it. The same client id is `GOOGLE_WEB_CLIENT_ID` in
    `env.json` and in the repo secrets (the Android ID token is issued for
    it).
  - **Android**: package `com.yerdema.dijitaldunyam`, one client per signing
    certificate SHA-1 (Play app signing key, upload key, debug key).
- Windows signs in in the browser and returns to
  `http://127.0.0.1:5318[2-4]/auth/callback` (`auth.additional_redirect_urls`
  in `config.jsonc`).
- An address that already has an e-mail account is linked to the same user
  (Supabase links verified e-mails).
