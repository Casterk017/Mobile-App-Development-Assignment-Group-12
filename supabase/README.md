# Supabase Backend (`supabase/`)

Shared PostgreSQL schema, Row-Level Security (RLS) policies, Storage buckets, RPCs, Edge Functions, and dummy seed script for the **Campus Safety & Incident Reporting System** (UTS Campus).

## 1. Apply SQL Migrations (in order)

Run all Supabase CLI commands from the **repository root** (not inside `Website/`):

```bash
npx supabase link --project-ref <YOUR_20_CHAR_PROJECT_REF>
npx supabase db push --remote
```

Or paste the migrations in order in the Supabase Dashboard **SQL Editor**:

1. `migrations/202611250001_core_schema.sql` — Tables, constraints, indexes, triggers (dynamic GPS verification from `campus_settings`, initial report timeline, automatic contribution points on resolution, chat sender snapshots).
2. `migrations/202611250002_rls_and_storage.sql` — Role helpers, RLS policies across all core tables, private `report-attachments` bucket, and public `pin-images` bucket.
3. `migrations/202611250003_rpcs_and_views.sql` — `get_pin_report_summaries`, `get_leaderboard` (Top 20 default), `get_my_rank`, `get_admin_dashboard_stats`, `get_or_create_department_chat`, `get_or_create_admin_super_admin_channel`, `update_report_status`.
4. `migrations/202611250004_seed_reference_data.sql` — Default UTS bounds (`campus_settings`), all 19 UTS preset pins, 6 initial `category_department_map` rows, and default `Campus Safety Circle` community channel.
5. `migrations/202612110001_staff_start_student_chat.sql` — `list_students_for_chat` and `get_or_create_student_chat` RPCs allowing staff (`admin` for own department, `super_admin` for any department) to initiate student support chats.
6. `migrations/202612300001_dynamic_departments_and_admin_signup.sql` — Dynamic `public.departments` table (replaces hardcoded 4-department `CHECK` constraints with `ON UPDATE CASCADE ON DELETE RESTRICT` foreign keys), pending-approval admin support (`role = 'admin'`, `department = NULL`, `requested_department`), immutable `profiles.role` trigger guard, Super Admin `DELETE` policy on `category_department_map`, `get_leaderboard` update allowing regular admins to view Admin rankings, and `supabase_realtime` publication on `public.profiles` for live pending-admin notifications.
7. `migrations/202612310001_profile_avatars.sql` — Adds nullable `profiles.avatar_url`, creates the public-read / owner-write `profile-avatars` Storage bucket (5 MB max, `jpeg`/`png`/`webp`, path `{auth.uid()}/avatar_{timestamp}.{ext}`), and adds `avatar_url` to `get_leaderboard` and `get_my_rank`.
8. `migrations/202701020001_super_admin_only_chat_moderation.sql` — Restricts `chat_messages` deletion and `chat_message_reports` moderation (`SELECT`/`UPDATE` on other users' flags) strictly to `super_admin` across `community` and `user_admin` channels.

## 2. Deploy Edge Functions

```bash
# Public endpoint for /login Admin Sign Up (must use --no-verify-jwt)
npx supabase functions deploy register-admin --no-verify-jwt

# Super Admin-only account management endpoint (JWT verified)
npx supabase functions deploy admin-accounts
```

- **`register-admin`** (public, `--no-verify-jwt`): Validates email, password (min 8 chars), display name, and optional `requestedDepartment`, and creates a pending admin user with `email_confirm: true` and hardcoded `app_metadata: { role: 'admin', department: null }`.
- **`admin-accounts`** (Super Admin JWT required): Uses the server-side `SUPABASE_SERVICE_ROLE_KEY` to handle `list_accounts`, `create_admin`, `assign_department` (strictly for `role = 'admin'` accounts, syncing both `auth.users.app_metadata` and `public.profiles`), `delete_account` (also cleans up any uploaded `profile-avatars/{userId}/` files), and `send_recovery_email`.

## 3. Seed Dummy Accounts & Sample Data

1. Install Website dependencies first (provides `@supabase/supabase-js`):
   ```bash
   cd Website && npm install && cd ..
   ```
2. Copy `supabase/.env.example` → `supabase/.env` and fill in `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`.
3. Run the idempotent seed script from the repo root:
   ```bash
   node --env-file=supabase/.env supabase/seed/seed.mjs
   ```

### Pre-Seeded Dummy Accounts (Default Password: `CampusSafe123!`)
- **Super Admin:** `superadmin@uts.edu.my`
- **Department Admins:** `facilities.admin@uts.edu.my`, `cleaner.admin@uts.edu.my`, `parking.admin@uts.edu.my`, `security.admin@uts.edu.my`
- **Students:** `fern@student.uts.edu.my`, `river@student.uts.edu.my`, `cedar@student.uts.edu.my`, `oak@student.uts.edu.my`, `iris@student.uts.edu.my`, `pine@student.uts.edu.my`
