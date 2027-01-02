# CampusSafe — User & Setup Instructions (Android App & Website)

Complete guide for installing, using, running locally, and deploying both the **CampusSafe Android Student App** and the **CampusSafe Web Portal** for the **UTS Campus Safety & Incident Reporting System**.

> **Who uses which platform?**
> - **UTS Students (`user`):** Use the **Android Mobile App** to sign up, submit incident reports, view campus map pins, chat, and earn contribution points.
> - **Department Admins (`admin`) & Super Admin (`super_admin`):** Use the **Web Admin Portal** (`/login`, `/admin`, `/superadmin`) to review and resolve reports, reply to students, manage categories/departments/map pins, and manage accounts.

---

## Quick Test Accounts (Pre-Seeded Demo Data)

Default password for all pre-seeded accounts: **`CampusSafe123!`**

| Role | Email | Platform |
| --- | --- | --- |
| **Super Admin** | `superadmin@uts.edu.my` | Website (`/login`) |
| **Facilities Admin** | `facilities.admin@uts.edu.my` | Website (`/login`) |
| **Cleaner Admin** | `cleaner.admin@uts.edu.my` | Website (`/login`) |
| **Parking Admin** | `parking.admin@uts.edu.my` | Website (`/login`) |
| **Security Admin** | `security.admin@uts.edu.my` | Website (`/login`) |
| **Students** | `fern@student.uts.edu.my`, `river@student.uts.edu.my`, `cedar@student.uts.edu.my`, `oak@student.uts.edu.my`, `iris@student.uts.edu.my`, `pine@student.uts.edu.my` | Android App |

---

# Part 1: Android Student App (`CampusSafe`)

## 1.1 How to Download & Install on an Android Phone

1. Open the **CampusSafe Website Landing Page** (`/`) in your Android phone's browser.
2. Tap **Download Android APK** (`app-release.apk`) — this downloads the latest release from GitHub Releases.
3. Open the downloaded `app-release.apk` file.
4. When Android prompts **"Install unknown apps"**, allow installation for your browser and tap **Install**.
5. Launch **CampusSafe** from your app drawer and allow **Location** (optional, for GPS verification & campus map) and **Notifications** (recommended on Android 13+ for live heads-up popups).

---

## 1.2 How to Use the Android App (Student Guide)

### 1. Sign Up, Sign In & Forgot Password
- **Create Account:** Tap **Sign Up**, enter your email, display name, public chat alias (shown in Community Chat and Rankings), and password (min 8 characters).
- **Sign In:** Enter your student email and password. *(Admin/Super Admin accounts cannot sign in to the student mobile app.)*
- **Forgot Password:** Tap **Forgot Password**, enter your email, and open the reset link sent to your inbox on your phone — it automatically launches **CampusSafe** (`campussafe://auth/recovery`) on the **Reset Password** screen.

### 2. Home Dashboard, Interactive Campus Map & Emergency Help
- **Home Tab:** Shows your greeting, profile picture, **Notifications** bell icon (with unread count), **Settings** button, recent report card, and interactive **UTS Campus Map** preview.
- **Interactive Map:** Tap the map to explore all **19 preset UTS campus pins**. Tap any pin to see building photos, privacy-safe summaries of reported/resolved incidents at that block, and a quick **Report here** button.
- **Emergency / Safety Help:** Tap the emergency help action on Home or Settings to view official campus safety contacts and launch the phone dialer after confirmation.

### 3. Submitting an Incident Report (Works Online & Offline)
1. Tap **Report** (from Home or a map pin).
2. Select a **Campus Pin** (or edit the location details), pick an active **Category**, and enter a clear **Title** and **Description**.
3. *(Optional)* Attach one or more **Evidence Photos** using the **Camera** or **Gallery** and preview them before submitting.
4. *(Optional)* Capture **GPS Location** — if you are within UTS campus bounds, the report receives a **GPS Verified On-Site** badge. *(Submitting off-campus or indoors without GPS is still allowed.)*
5. Tap **Submit**:
   - **Online:** Uploads photos privately, creates a sequential tracking code (e.g., `UTS-1001`), and routes the report automatically to the responsible department.
   - **Offline:** Saves the draft and local photo copies safely inside the app's **SQLite Offline Outbox** (`pending_reports`) and syncs automatically once connectivity returns.

### 4. Tracking Reports & Managing the Offline Outbox (`My Reports` Tab)
- View summary metrics and newest-first paginated report history (loads latest 10 at a time with load-more support).
- Tap any report to see its full **Audit Timeline** (`Pending → In Progress → Resolved / Rejected`), staff notes, and attached photos.
- If you submitted reports while offline, the **Offline Outbox Panel** appears at the top of **My Reports** so you can monitor syncing status, review uncertain submissions, retry, or discard drafts.

### 5. Two-Mode Real-Time Chat (`Chat` Tab)
Students have two chat options (with live unread badges and offline message queueing):
1. **Campus Safety Circle (Community Chat):** Campus-wide group chat for all students and staff. Shows privacy-safe aliases & staff role badges; supports **flagging inappropriate messages** and **blocking specific senders**.
2. **Department Support Chat:** Pick a campus department (**Facilities**, **Cleaner**, **Parking**, or **Security**) to open a private support thread directly with that department's admins.
- **Offline Chat Outbox:** Messages sent while offline are queued locally and automatically sent once reconnected.

### 6. Live Notification Popups & Notifications Page
- Whenever a department admin updates your report status, adds a staff note, or replies in chat (while you are not viewing that chat room):
  - An **In-App Floating Banner** slides up above the bottom bar (tap to open the report or switch to Chat; swipe down or tap `×` to dismiss).
  - A **Native Android OS Heads-Up Notification** appears in the status bar while the app is open/resumed.
- Tap the **Bell** icon on Home anytime to view your full report notification history.

### 7. Contribution Points & Leaderboard (`Ranking` Tab)
- When a report you submitted transitions to **Resolved**, the database automatically awards **+20 points** (`0` points for pending or rejected reports).
- Switch between **Monthly** and **All Time** to view the **Top 20** podium rankings plus your exact personal rank (even if outside the Top 20). Rankings are also cached locally for offline viewing.

### 8. Profile Picture, Language, Theme & Sign Out (`Settings`)
- **Edit Profile:** Update your display name, public chat alias, or tap your avatar to **upload/replace** (Camera or Gallery, max 5 MB JPG/PNG/WebP) or **remove** your profile picture.
- **Language:** Switch seamlessly between **English**, **Bahasa Melayu**, and **中文 (Chinese)**.
- **Theme:** Switch between **Light**, **Dark**, or **System** appearance.
- **Sign Out:** Signing out automatically wipes your personal SQLite cache (`cached_profile`, `cached_reports`, `cached_messages`, `pending_reports`) and local photo copies so shared devices never leak student data.

---

## 1.3 Developer Instructions: Running & Building the Android App

### Prerequisites
- Flutter SDK (Dart `^3.13.5`), Android Studio / Android SDK, and a running Android emulator or USB-debugging device.

### Setup & Run
1. Copy `Android/.env.example` → `Android/.env` and fill in your Supabase public credentials (base URL without `/rest/v1/`):
   ```env
   SUPABASE_URL=https://<your-project-ref>.supabase.co
   SUPABASE_ANON_KEY=<your-anon-public-key>
   ```
2. Add your Google Maps Android API key to `Android/android/local.properties`:
   ```properties
   MAPS_API_KEY=<your-google-maps-android-key>
   ```
3. Fetch packages and run using the explicit entrypoint:
   ```powershell
   cd Android
   flutter pub get
   flutter run -t lib/UserDashboard/UserDashboard.dart
   ```
   *(In Android Studio, set the run configuration Dart entrypoint to `lib/UserDashboard/UserDashboard.dart`.)*

### Run Tests & Build Release APK
```powershell
cd Android

# Run automated unit & widget tests
flutter test

# Build signed release APK (bundles .env & MAPS_API_KEY)
flutter build apk --release -t lib/UserDashboard/UserDashboard.dart
```
Output APK location: `Android/build/app/outputs/flutter-apk/app-release.apk`.

### Publishing a New APK to GitHub Releases
1. Open **GitHub → Releases → Draft a new release** on `Casterk017/Mobile-App-Development-Assignment-Group-12`.
2. Enter a version tag (e.g., `v1.0.1`) and title (e.g., `CampusSafe v1.0.1 (Android)`).
3. Drag and drop `Android\build\app\outputs\flutter-apk\app-release.apk` (keep the exact filename **`app-release.apk`**).
4. Click **Publish release** — the Website landing page's `/releases/latest/download/app-release.apk` button updates automatically.

---

# Part 2: CampusSafe Website (Landing Page & Admin Portal)

## 2.1 How to Use the Website

### Public Landing Page (`/`)
- Displays the **Download Android APK** button (linked to GitHub Releases), step-by-step Android installation instructions for students, light/dark theme toggle, and an **Admin Sign In** button leading to `/login`.

### Admin Sign In, Admin Sign Up & Password Recovery (`/login`)
- **Admin Sign In:** Enter your Department Admin or Super Admin email and password. *(Student accounts are blocked and directed to the Android app.)*
- **Admin Sign Up (Pending Approval Flow):**
  1. Switch to the **Admin Sign Up** tab on `/login`.
  2. Enter your full name, email, password (min 8 characters), and optional preferred department.
  3. After signing in, your account is held safely on the **Waiting for department assignment** screen until a **Super Admin** assigns your department.
  4. Once assigned, click **Check approval status** to refresh your session and enter `/admin`.
- **Forgot Password:** Click **Forgot password?** on `/login`, enter your email, and open the reset link to set a new password at `/reset-password`.

### Department Admin Portal (`/admin/*`)
- **Overview (`/admin`):** View your department's waiting/pending/in-progress/resolved/rejected report metrics, status breakdown bar, newest pending reports, and the **Admin ranking** leaderboard (Monthly / All Time — admins earn **+10 points** per resolved report).
- **Reports (`/admin/reports`):** Filter reports assigned to your department by status tab, category, campus location, or search text (title / report ID). Click **Details** to inspect reporter info, GPS verification badge, private evidence photos (via signed URLs), audit timeline, and update the status (`Pending`, `In progress`, `Resolved`, `Rejected`) with a staff note.
- **Chat (`/admin/chat`):**
  - Reply to student support chats routed to your department or click **`+`** next to **Students** to start a new student conversation.
  - Chat privately with the **Super Admin** under **Super Admin**.
  - Participate in **Campus Safety Circle** *(only the Super Admin has message moderation/deletion privileges)*.
- **My Profile (Top-Right Profile Chip):** Update your display name, chat alias, password, or **Upload / Change / Remove** your profile picture (JPG/PNG/WebP, max 5 MB), which updates across the topbar, Accounts, Rankings, and Chat.
- **Notifications & Theme:** Click the **Bell** icon to review live notifications or enable desktop browser alerts; click the **Sun/Moon** button to toggle Light/Dark mode.

### Super Admin Portal (`/superadmin/*`)
Includes everything above across **all departments**, plus exclusive system controls:
- **System Overview (`/superadmin`):** System-wide donut chart, per-department workload comparison, per-category volume, both **Admin ranking** and **Student ranking**, and an automatic alert banner whenever unassigned admins are waiting.
- **Categories & Departments Manager (`Categories & departments` button on Overview):**
  - **Report Categories tab:** Add new categories (auto-slugified key + display label + routed department), inline-edit label/department, activate/deactivate categories, or delete unused categories.
  - **Admin Departments tab:** Add new departments, rename existing ones, activate/deactivate, or delete unused departments.
  - *(Safe Delete: Categories or departments referenced by existing reports, admins, or chats cannot be hard-deleted to preserve history — deactivate them instead.)*
- **Accounts & Pending Admin Approvals (`/superadmin/accounts`):**
  - Live alerts (Notification Bell, pop-up Toasts, Desktop notifications, yellow count badge on **Accounts** in the sidebar, and **Pending approval** tab) trigger immediately when a new admin signs up.
  - Click **Assign dept** / **Department** on any `Admin` account to assign, reassign, or unassign their department. *(Roles are permanently fixed — Student, Admin, and Super Admin accounts never mix.)*
  - Click **+ Create admin** to provision a new admin directly, **Recovery email** to send a password reset link without ever viewing passwords, or **Delete** to hard-delete an account while preserving historical reports/messages as "Deleted user".
- **Interactive Campus Map (`/superadmin/map`):** Add, edit, upload photos for, and delete preset UTS campus pins (historical reports remain intact via `ON DELETE SET NULL`), and edit/expand the UTS campus GPS bounds (`campus_settings`) used for server-side GPS verification.
- **Full Reports & Chat Moderation:** Delete reports if needed, filter student support chats by department, open private chats with any Department Admin, and (exclusively as Super Admin) moderate/delete messages across both **Community** and student–admin (`user_admin`) threads.

---

## 2.2 Developer Instructions: Running & Deploying the Website

### Local Development
1. Copy `Website/.env.example` → `Website/.env` and fill in:
   ```env
   VITE_SUPABASE_URL=https://<your-project-ref>.supabase.co
   VITE_SUPABASE_ANON_KEY=<your-anon-public-key>
   VITE_MAPS_API_KEY=<your-google-maps-javascript-api-key>
   # Optional overrides for the `/` APK download button:
   # VITE_APK_DOWNLOAD_URL=https://github.com/Casterk017/Mobile-App-Development-Assignment-Group-12/releases/latest/download/app-release.apk
   # VITE_APK_VERSION=v1.0.0
   ```
2. Install dependencies and start the Vite dev server:
   ```powershell
   cd Website
   npm install
   npm run dev
   ```
3. Verify TypeScript type-checking and production build:
   ```powershell
   npm run build
   ```

### Deploying Website Only to Vercel (`campussafe.git`)
Vercel deploys from the standalone **`https://github.com/Casterk017/campussafe.git`** repo mirroring only the `website/` folder:
```powershell
# One-time remote setup (from monorepo root):
git remote add campussafe https://github.com/Casterk017/campussafe.git

# Push committed changes inside website/ to trigger Vercel redeploy:
git subtree push --prefix=website campussafe main
```
**Vercel Settings Checklist:**
- **Root Directory:** leave empty / `./`
- **Environment Variables:** set `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_MAPS_API_KEY`.

---

# Part 3: Supabase Backend & Troubleshooting

## 3.1 Applying Migrations, Edge Functions & Seed Data
Run from the **repository root** (not inside `Website/`):
```powershell
# 1. Link Supabase project (20-char project ref, NOT the full URL)
npx supabase link --project-ref <YOUR_20_CHAR_PROJECT_REF>

# 2. Push all SQL migrations
npx supabase db push --remote

# 3. Deploy Edge Functions (--no-verify-jwt is required for register-admin)
npx supabase functions deploy register-admin --no-verify-jwt
npx supabase functions deploy admin-accounts

# 4. Seed demo accounts & sample reports (requires supabase/.env with SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY)
node --env-file=supabase/.env supabase/seed/seed.mjs
```

## 3.2 Required Supabase Auth URL Configuration
In **Supabase Dashboard → Authentication → URL Configuration**:
- **Site URL:** `https://<your-vercel-domain>.vercel.app`
- **Redirect URLs:** add all of:
  - `campussafe://auth/recovery` *(required so Android Forgot Password opens the app instead of `localhost`)*
  - `https://<your-vercel-domain>.vercel.app/reset-password` *(required for Web Admin password reset)*
  - `http://localhost:5173/reset-password` *(optional, for local Vite testing)*

## 3.3 Common Troubleshooting
- **Android Forgot Password email opens `localhost:3000`:** Ensure `campussafe://auth/recovery` is added under **Supabase → Authentication → URL Configuration → Redirect URLs**, click **Save**, and request a **new** reset email.
- **Android app says "CampusSafe sign-in could not be initialized":** Check `Android/.env` has exact keys `SUPABASE_URL` (without `/rest/v1/`) and `SUPABASE_ANON_KEY` (the public anon key).
- **Android Google Map shows blank tiles:** Confirm `MAPS_API_KEY` is set in `Android/android/local.properties` and the Maps SDK for Android is enabled in Google Cloud Console.
- **New Admin signed up on `/login` but can't enter `/admin`:** Have the Super Admin open **Accounts → Pending approval** and assign them a department; the admin then clicks **Check approval status**.
- **Website APK download returns 404:** Confirm `Casterk017/Mobile-App-Development-Assignment-Group-12` is **Public** and has a published GitHub Release containing an asset named exactly `app-release.apk`.
