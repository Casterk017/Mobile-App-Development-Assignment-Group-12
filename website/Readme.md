# CampusSafe Web Portal (`Website/`)

TypeScript + React + Vite web application for the **UTS Campus Safety & Incident Reporting System**. Hosts the public Android APK download landing page (`/`) and the administrator-only management portal (`/login`, `/admin`, `/superadmin`).

> **Note:** Student sign-up and incident reporting take place inside the **Android mobile app**. The web portal at `/login` is strictly for Department Admins and the Super Admin.

---

## 1. Routes & Key Features

| Route | Access | Features |
| --- | --- | --- |
| `/` | Public | Landing page (`src/Landing/LandingPage.tsx`) with direct Android APK download via GitHub Releases (`releases/latest/download/app-release.apk`) and quick entry to the Admin Portal (`/login`). |
| `/login` | Public / Pending Admin | **Admin Sign In**, **Admin Sign Up** (creates a pending admin with `department = null` via `register-admin`), **Forgot Password**, and a **Waiting for department assignment** screen for signed-in unassigned admins (with live status re-check & session JWT refresh). |
| `/reset-password` | Recovery Link | Completes Supabase email password recovery. |
| `/admin/*` | Assigned `admin` | Department-scoped Overview (stats + **Admin ranking**), Reports queue & details, Real-Time Chat (Community + own department student threads + Super Admin direct chat), and **My profile** (display name, alias, password, and **profile picture upload/remove**). |
| `/superadmin/*` | `super_admin` | System-wide Overview with **Categories & departments** manager modal (`SystemConfigModal.tsx`: add/edit/activate/deactivate/safe-delete categories & departments), **Accounts** management (assign/change/unassign admin departments, create admin, recovery emails, hard delete — fixed roles with no user↔admin mixing), live **pending-admin notifications** (bell, toasts, desktop alerts, sidebar badge, overview banner), interactive **Campus Map** pins & GPS bounds editor, full Reports queue, Chat moderation across Community & student threads, and **My profile** picture upload/remove (rendered across the topbar, Accounts, Rankings, and Chat). |

---

## 2. Local Setup

1. Copy `Website/.env.example` → `Website/.env` and configure:
   ```env
   VITE_SUPABASE_URL=https://<project-ref>.supabase.co
   VITE_SUPABASE_ANON_KEY=<your-anon-public-key>
   VITE_MAPS_API_KEY=<your-google-maps-js-api-key>
   # Optional overrides for the `/` APK download button:
   # VITE_APK_DOWNLOAD_URL=https://github.com/Casterk017/Mobile-App-Development-Assignment-Group-12/releases/latest/download/app-release.apk
   # VITE_APK_VERSION=v1.0.0
   ```
2. Install dependencies and run locally:
   ```bash
   cd Website
   npm install
   npm run dev
   ```
3. Verify TypeScript types and production bundle:
   ```bash
   npm run build
   ```

---

## 3. Deploying to Vercel (`campussafe.git`)

Vercel is connected to **`https://github.com/Casterk017/campussafe.git`**, which tracks only the `website/` folder at its repository root.

```bash
# One-time remote setup from the monorepo root:
git remote add campussafe https://github.com/Casterk017/campussafe.git

# After committing changes under website/:
git subtree push --prefix=website campussafe main
```

In Vercel Project Settings, leave **Root Directory** empty / `./` and add `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_MAPS_API_KEY` (plus optional `VITE_APK_DOWNLOAD_URL` / `VITE_APK_VERSION`).

For Database wrapper usage, see [`src/Database/README.md`](src/Database/README.md).
