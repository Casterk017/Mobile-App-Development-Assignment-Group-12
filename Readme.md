# UTS Campus Safety & Incident Reporting System

**Repository:** `Mobile-App-Development-Assignment-Group-12`

---

## 1. What This Project Is About

The **UTS Campus Safety & Incident Reporting System** is a cross-platform mobile and web application built for the **University of Technology Sarawak (UTS)** campus community for a Mobile App Development course assignment. Students report on-campus safety, maintenance, cleanliness, and parking issues via a **Flutter (Android)** mobile app, while department staff and a Super Admin triage, resolve, and oversee campus operations through a **TypeScript + Vite** web admin portal backed by **Supabase** (PostgreSQL, Auth, Row-Level Security, Storage, Realtime, and Edge Functions).

- **Architecture Strategy:** The repository uses a **decoupled monorepo** split into two independent client folders (`Android/` and `Website/`) plus a shared backend folder (`supabase/`). Every team member works inside an isolated feature folder and interacts with Supabase strictly through standardized wrapper functions (`Database/`), preventing merge conflicts and keeping UI code completely separated from raw database queries.

### Tech Stack

- **Mobile Application (`Android/`):** Flutter (Dart) with `supabase_flutter`, `flutter_dotenv`, `google_maps_flutter`, `geolocator`, `sqflite`, `image_picker`, `shared_preferences`, `url_launcher`, and `flutter_local_notifications`
- **Web Administration Portal (`Website/`):** TypeScript + Vite (`@supabase/supabase-js`)
- **Backend, Auth & Security (`supabase/` + `Database/`):** Supabase (PostgreSQL, Auth, Row-Level Security, Storage, Realtime, Edge Functions), environment-variable secret management (`.env`), and pre-seeded dummy data for testing.

### System Roles & Access Model

- **Student (`user`):** Self-registers inside the Android mobile app; submits incident reports anchored to campus map pins (with offline SQLite caching & queued submission support), tracks report timelines, participates in community and department chats, and earns contribution points.
- **Department Admin (`admin`):** Either provisioned directly by the Super Admin or self-registered via **Admin Sign Up** on `/login` in a **pending-approval** state (`department = null`) until the Super Admin assigns them to a department (seeded with **`facilities`**, **`cleaner`**, **`parking`**, and **`security`**, plus any custom departments added by the Super Admin). Regular admins have scoped access to their department's reports, student support chats, Community chat participation, and the **Admin ranking** leaderboard.
- **Super Admin (`super_admin`):** Full system oversight across all departments, accounts (including assigning/reassigning admin departments with live pending-admin notifications), dynamic report categories & departments, interactive map pins, campus GPS boundaries, chat moderation, and both student and admin leaderboards.
- **Fixed Account Roles:** `user`, `admin`, and `super_admin` accounts never mix — roles are permanently fixed and cannot be promoted or demoted.

### Team Roles & Ownership

- `Casterk017` — Project Architecture, Supabase Backend, RLS Security Rules & Cross-Platform `Database/` Wrappers
- `joey4111` — Web Admin & Super Admin Dashboard UI
- `Kaisheng1030` — Mobile User Dashboard UI & Analytics
- `HamsterSaMe` — Mobile Interactive Map, Preset Pins & GPS Location Verification
- `wongenxi` — Cross-Platform Incident Reporting (Mobile Submission & Web Display)

---

## 2. What Each Folder Is For

```text
Mobile-App-Development-Assignment-Group-12/
├── .github/
│   └── CODEOWNERS
├── supabase/
│   ├── migrations/
│   │   ├── 202611250001_core_schema.sql
│   │   ├── 202611250002_rls_and_storage.sql
│   │   ├── 202611250003_rpcs_and_views.sql
│   │   ├── 202611250004_seed_reference_data.sql
│   │   ├── 202612110001_staff_start_student_chat.sql
│   │   ├── 202612300001_dynamic_departments_and_admin_signup.sql
│   │   ├── 202612310001_profile_avatars.sql
│   │   └── 202701020001_super_admin_only_chat_moderation.sql
│   ├── functions/
│   │   ├── admin-accounts/index.ts
│   │   └── register-admin/index.ts
│   ├── seed/
│   │   └── seed.mjs
│   ├── .env.example
│   ├── .gitignore
│   └── README.md
├── Android/
│   ├── android/
│   ├── ios/
│   ├── lib/
│   │   ├── Database/
│   │   │   └── local/
│   │   ├── Map/
│   │   ├── Report/
│   │   └── UserDashboard/
│   ├── test/
│   ├── web/
│   ├── .env.example
│   ├── .gitignore
│   ├── pubspec.yaml
│   └── README.md
├── Website/
│   ├── src/
│   │   ├── AdminDashboard/
│   │   ├── Database/
│   │   ├── Landing/
│   │   ├── Report/
│   │   ├── App.tsx
│   │   └── main.tsx
│   ├── index.html
│   ├── .env.example
│   ├── .gitignore
│   ├── package.json
│   ├── Readme.md
│   ├── tsconfig.json
│   ├── vercel.json
│   └── vite.config.ts
├── .gitignore
└── Readme.md
```

### Root & Backend Folders

- `.github/CODEOWNERS`: Enforces folder-level Pull Request review rules so teammates only modify their own modules.
- `supabase/` (Owner: `@Casterk017`): Contains all PostgreSQL SQL migrations (schema, triggers, RLS, storage policies, RPCs, dynamic departments, reference data), the `admin-accounts` and `register-admin` Edge Functions, and the idempotent `seed/seed.mjs` dummy-data script. See [`supabase/README.md`](supabase/README.md).
- `.gitignore` (Root): Prevents OS junk files, IDE configs (`.vscode/`, `.idea/`), and sensitive `.env` secret files from being committed anywhere in the repository.

### Mobile App Folders (`Android/`)

1. `Android/lib/UserDashboard/` (Owner: `@KaiSheng1030`): Mobile authentication (sign-in, sign-up, password recovery), profile editing with camera/gallery **profile photo** upload & removal, multilingual localization (`en`, `ms`, `zh`), emergency/safety help dialog, Home dashboard with live campus location & recent report card, multi-photo incident submission with pre-submit photo previews, **My Reports** overview + paginated history + **offline outbox panel**, in-app **report notifications** & unread chat badges, podium-style Top-20 + personal rank leaderboard (with offline cache), and two-mode live chat with an **offline chat outbox**.
2. `Android/lib/Map/` (Owner: `@HamsterSaMe`): Interactive UTS campus map widget, preset pin markers, quick-report pin sheet, local **campus building photo caching** (`campus_location_image_cache.dart`), privacy-safe pin report summaries, and on-demand GPS capture logic.
3. `Android/lib/Report/` (Owner: `@wongenxi`): Mobile incident report form (loading dynamic active categories) and multi-photo submission logic.
4. `Android/lib/Database/` (Owner: `@Casterk017`): Standardized Dart Supabase wrapper services, immutable models, Realtime helpers, typed `DatabaseException` handling, and the SQLite offline cache + guarded FIFO pending report outbox (`local/`). See [`Android/lib/Database/README.md`](Android/lib/Database/README.md).

### Web Portal Folders (`Website/`)

1. `Website/src/Landing/` (Owner: `@Casterk017`): Public landing page at `/` featuring direct Android APK download via GitHub Releases (`releases/latest/download/app-release.apk`) and entry to the administrator-only `/login` portal (with clear messaging that student sign-up lives in the Android app).
2. `Website/src/AdminDashboard/` (Owner: `@joey4111`): Web interface for Department Admins and the Super Admin (admin sign-in & pending-approval sign-up, analytics, Super Admin category & department manager modal, map pin & campus bounds management, account department assignment with real-time pending-admin alerts, and multi-tier chat/moderation).
3. `Website/src/Report/` (Owner: `@wongenxi`): Web report list (paginated), Report Details view with audit timeline & signed photo URLs, and status resolution controls.
4. `Website/src/Database/` (Owner: `@Casterk017`): Strongly typed TypeScript Supabase wrapper services for the Vite web portal. See [`Website/src/Database/README.md`](Website/src/Database/README.md) and [`Website/Readme.md`](Website/Readme.md).

---

## 3. Main Features & Architecture

### A. Interactive Campus Map & Dynamic Pin Management

- **Preset Campus Pins (`preset_pins`):** Preloaded with 19 UTS campus locations (coordinates, block/section details, and public building photos stored in the `pin-images` bucket).
- **Privacy-Safe Pin Summaries (`get_pin_report_summaries`):** Tapping a map pin displays non-sensitive incident summaries (title, reported date, solved/unsolved status) without exposing reporter identities.
- **Super Admin Map Controls (`pinService`):** The Super Admin can add, edit, upload photos for (`uploadPinImage`), and delete obsolete campus pins (`deletePresetPin`). `reports.pin_id` uses `ON DELETE SET NULL` so historical reports remain intact via their `reports.location` text snapshot.
- **Expandable Campus Bounds (`campus_settings`):** UTS GPS boundaries are stored in a Super Admin-editable settings table (`getCampusBounds` / `updateCampusBounds`) rather than hardcoded, allowing campus coverage to expand without SQL migrations.

### B. Incident Reporting, Dynamic Categories & GPS Trust Verification

- **Dynamic Categories & Admin Departments (`category_department_map` & `departments`):** Report categories (`lighting`, `facilities`, `access`, `environment`, `parking`, `security`, plus custom categories) route incoming reports to dynamic admin departments (seeded with `facilities`, `cleaner`, `parking`, `security`). The Super Admin can add, edit/rename, activate/deactivate, or safely delete unused categories and departments from the **Categories & departments** modal (`ON DELETE RESTRICT` blocks deletion if referenced by historical reports/admins/chats and guides archiving instead).
- **On-Demand GPS Trust Badge:** Optional reporter GPS coordinates (`reporter_lat`, `reporter_lng`) are verified server-side by a database trigger against `campus_settings` bounds to stamp `is_gps_verified`, without blocking students who submit reports after leaving campus or from areas with weak indoor GPS.
- **Private Multi-Photo Evidence (`report-attachments`):** Students can attach multiple photos per report, stored in a private bucket and served via short-lived, RBAC-gated signed URLs.
- **Paginated Report History & Audit Timeline (`report_updates`):** Reports generate sequential tracking codes (`UTS-1001`, etc.), log status transitions (`pending`, `in_progress`, `resolved`, `rejected`) with staff notes, and load newest-first in paginated batches of the **latest 10** (`limit = 10`, `offset = 0`) returning `{ items, totalCount, hasMore }`.
- **Offline Support & Sync (`Android/lib/Database/local/` + `UserDashboard/`):** Full mobile offline support backed by SQLite (`campus_safety_cache.db`, schema v2) and local caches: caches campus pins & building photos, GPS bounds, categories, student profile + avatar (`avatar_url` / `avatar_local_path`), reports, leaderboards, and recent chats; queues offline **report submissions** (with guarded `safeMode` duplicate protection, outbox panel UI, and retry-after-review) and **chat messages** while offline, and wipes user-owned data automatically on sign-out.

### C. Automated Contribution Ledger & Leaderboards

- **Append-Only Points Ledger (`contribution_events`):** When a report transitions to `resolved`, an idempotent database trigger automatically awards **+20 points** to the reporting student and **+10 points** to the resolving admin (`0` points for pending or rejected reports, preventing spam farming).
- **Top 20 + Personal Rank (`get_leaderboard` & `get_my_rank`):** Computes **Monthly** and **All-Time** rankings dynamically from timestamped ledger events (no manual monthly reset cron required), returning the **Top 20** alongside the logged-in user's exact rank even if outside the Top 20. Both Department Admins and the Super Admin can view **Admin ranking** (students remain restricted to Student rankings).

### D. Two-Mode Real-Time Chat & Tiered Moderation

- **Mobile Chat (Strictly 2 Options):**
  1. **Community Chat (`Campus Safety Circle`):** A campus-wide real-time group chat for all users, with server-stamped sender aliases/role badges, user-level sender blocking (`chat_blocked_users`), and message flagging (`chat_message_reports`).
  2. **Department Admin Chat (`user_admin`):** Students select an active department (seeded with **Facilities**, **Cleaner**, **Parking**, and **Security** — strictly excluding Super Admin) via `get_or_create_department_chat` to open a direct support thread visible to all admins in that department and overseen by the Super Admin.
- **Web Portal Staff Chat & Super Admin Moderation:** Includes private **Admin ↔ Super Admin** (`admin_super_admin`) channels and staff-initiated student support threads (`list_students_for_chat` & `get_or_create_student_chat`) on the web portal. **Only the Super Admin** has chat moderation privileges (`DELETE` messages & review/dismiss flags) across both **Community** (`community`) and student–admin (`user_admin`) threads; regular Department Admins can participate in chats without delete/moderation access.

### E. Security, Admin Self-Registration, Account Provisioning & Password Recovery

- **Strict Database Isolation (`Database/` Wrappers):** All Supabase queries, Realtime subscriptions, and typed error handling (`DatabaseException`) are encapsulated inside `Android/lib/Database/` (Dart) and `Website/src/Database/` (TypeScript).
- **Profile Pictures (`profile-avatars` Storage + `profiles.avatar_url`):** Public-read, owner-write Storage bucket (max 5 MB, JPEG/PNG/WebP, scoped to `{auth.uid()}/...`) backed by `profiles.avatar_url`, leaderboard RPCs (`get_leaderboard` & `get_my_rank`), and SQLite v2 offline profile caching. Both **students on Android** (camera/gallery picker + preview in **Edit Profile**) and **Admins / Super Admin on the web portal** (**My profile**) can upload, preview, replace, or remove their profile picture, with automatic initials fallback everywhere.
- **In-App Notifications, Live Popups, Unread Badges & Localization (Mobile):** Students receive account-scoped report status notifications (`student_notifications_page.dart`), live **in-app floating notification banners** and **Android OS heads-up notifications** (`flutter_local_notifications`, channel `campussafe_alerts`, with anti-spam startup baseline & active-room suppression for both report updates and incoming chat messages), unread indicators on chat rooms & navigation, emergency/safety contact actions (`safety_help.dart`), and full **English (`en`), Bahasa Melayu (`ms`), and Chinese (`zh`)** UI localization.
- **Admin Sign-Up with Pending Approval (`register-admin` Edge Function):** Staff can request an administrator account directly on `/login` (**Admin Sign Up** tab). The server hardcodes `role = 'admin'` and `department = null` (`email_confirm: true`), holding the account on a **Waiting for department assignment** screen with zero report/chat RLS access until approved.
- **Real-Time Super Admin Alerts & Department Assignment (`admin-accounts` Edge Function):** When a new unassigned admin signs up, the Super Admin receives live **Notification Bell items, pop-up Toasts, Desktop alerts, an Accounts sidebar badge, and an Overview banner**. In **Accounts**, the Super Admin can assign, change, or unassign departments on `role = 'admin'` accounts (syncing `auth.users.app_metadata` + `public.profiles`), create admins directly, hard-delete accounts (`ON DELETE SET NULL` preserving campus history), and send privacy-preserving password recovery emails. Account roles (`user`, `admin`, `super_admin`) remain strictly immutable.

---

## 4. Team Workflow & Local Setup

### Collaboration Rules

- **Stay in Your Assigned Folder & Branch:** Work on your feature branch (`UserDashboard`, `AdminDashboard`, `Map`, `Report`, `Database`) and only create/edit files inside your designated folder(s).
- **Use Only Wrapper Functions for Data:** Import from `Android/lib/Database/database.dart` (mobile) or `Website/src/Database` (web) — never run raw Supabase queries in UI files.
- **Never Commit Secrets:** Copy `.env.example` → `.env` locally (ignored by Git). Only use the public **anon** key in `Android/.env` and `Website/.env`; keep `SUPABASE_SERVICE_ROLE_KEY` strictly in `supabase/.env` for local seeding.
- **Merge via Pull Request:** Open a PR into `main` when ready; `.github/CODEOWNERS` enforces review by `@Casterk017` or `@HamsterSaMe`.

### Quick Start

#### 1. Clone the repository

```bash
git clone https://github.com/Casterk017/Mobile-App-Development-Assignment-Group-12.git
cd Mobile-App-Development-Assignment-Group-12
```

#### 2. Configure Environment Variables

- **Mobile:**
  - Copy `Android/.env.example` → `Android/.env` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`)
  - Add `MAPS_API_KEY=<your-google-maps-android-key>` to `Android/android/local.properties`
- **Web:** Copy `Website/.env.example` → `Website/.env` (`VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `VITE_MAPS_API_KEY`)
- **Backend Seed (Database Owner only):** Copy `supabase/.env.example` → `supabase/.env` (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`)

*(Use the base project URL `https://<project-ref>.supabase.co` without `/rest/v1/`.)*

#### 3. Run the Flutter Mobile App

```bash
cd Android
flutter pub get
flutter run -t lib/UserDashboard/UserDashboard.dart
```

#### 4. Run the Admin Website (in a separate terminal)

```bash
cd Website
npm install
npm run dev
```

*(Run `npm run build` to verify TypeScript type-checking and production Vite bundling.)*

#### 5. Deploy Website Only to Vercel (`campussafe.git`)

The Vercel deployment is connected to the standalone repository **`https://github.com/Casterk017/campussafe.git`**, which mirrors **only** the `website/` folder at its repository root.

First-time setup (once per machine):
```bash
git remote add campussafe https://github.com/Casterk017/campussafe.git
```

Whenever you commit new changes under `website/`, push only the `website/` folder to trigger a Vercel redeploy:
```bash
git subtree push --prefix=website campussafe main
```

**Vercel Configuration Checklist:**
- **Root Directory:** leave empty / `./` (since `package.json`, `index.html`, and `vercel.json` sit at the root of `campussafe.git`).
- **Environment Variables:** set `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_MAPS_API_KEY` in Vercel Project Settings.
- **Supabase Auth Redirect URLs:** add your Vercel reset URL (e.g. `https://<your-vercel-domain>/reset-password`) and Android deep link (`campussafe://auth/recovery`) under **Supabase Dashboard → Authentication → URL Configuration → Redirect URLs**.

#### 6. Pre-Seeded Test Accounts (Default Password: `CampusSafe123!`)

- **Super Admin:** `superadmin@uts.edu.my`
- **Department Admins:** `facilities.admin@uts.edu.my`, `cleaner.admin@uts.edu.my`, `parking.admin@uts.edu.my`, `security.admin@uts.edu.my`
- **Students:** `fern@student.uts.edu.my`, `river@student.uts.edu.my`, `cedar@student.uts.edu.my`, `oak@student.uts.edu.my`, `iris@student.uts.edu.my`, `pine@student.uts.edu.my`

For Supabase CLI migration push, Edge Function deployment, and seeding commands, see [`supabase/README.md`](supabase/README.md).
