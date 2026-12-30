# Website Database Module (`Website/src/Database/`)

Strongly typed TypeScript Supabase wrappers for the Web Admin & Super Admin Portal (`AdminDashboard/`, `Landing/`, and `Website/src/Report/`).

## 1. Local Setup

1. Copy `Website/.env.example` → `Website/.env` and fill in `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_MAPS_API_KEY` (for the Super Admin Google Maps page).
2. Optional landing-page overrides: `VITE_APK_DOWNLOAD_URL` and `VITE_APK_VERSION` (defaults to the latest GitHub Release APK).
3. Install dependencies and run the dev server inside `Website/`:
   ```bash
   cd Website
   npm install
   npm run dev
   ```
   *(Run `npm run build` for `tsc --noEmit && vite build`.)*

## 2. Quick Usage by Role

```ts
import {
  authService,
  categoryService,
  departmentService,
  pinService,
  reportService,
  accountService,
  leaderboardService,
  chatService,
} from '../Database';

// 1. Login gate, session JWT refresh, self-profile, avatar & directory helpers
const profile = await authService.signInAdmin(email, password);
const refreshed = await authService.refreshSessionAndProfile(); // picks up newly assigned department claims
await authService.updateMyProfile({ displayName: 'Encik Hafiz', publicAlias: 'Facilities Admin' });
const withAvatar = await authService.uploadMyAvatar(imageFile); // uploads to `profile-avatars/{userId}/` (<= 5 MB jpg/png/webp)
const withoutAvatar = await authService.removeMyAvatar();
await authService.changeMyPassword('NewSecurePass123!');
const staff = await authService.listStaffProfiles();
const students = await authService.listStudentProfiles();
const lookup = await authService.getProfilesByIds([profile.id]);

// 2. Paginated reports (defaults to latest 10, newest first; RLS auto-scopes by role)
const page = await reportService.getReports({ limit: 10, offset: 0 });
// page.items, page.totalCount, page.hasMore

// 3. Report details, resolution & Super Admin delete
const details = await reportService.getReportDetails(page.items[0].id);
await reportService.updateReportStatus(reportId, 'resolved', 'Handrail tightened and verified.');
await reportService.deleteReport(reportId); // Super Admin only (RLS enforced)

// 4. Super Admin: Dynamic category & department management (safe delete + archive)
const depts = await departmentService.getAllDepartments();
const activeDepts = await departmentService.getActiveDepartments(); // also readable on /login
await departmentService.createDepartment('it_support', 'IT Support');
await departmentService.updateDepartment('it_support', { displayLabel: 'Campus IT', isActive: true });
await departmentService.deleteDepartment('it_support'); // throws DatabaseException('department_in_use') if referenced

await categoryService.createCategoryMapping('wifi', 'Campus Wi-Fi Outage', 'it_support');
await categoryService.updateCategoryMapping('wifi', { displayLabel: 'Wi-Fi Outage', department: 'facilities' });
await categoryService.toggleCategoryActive('wifi', false);
await categoryService.deleteCategoryMapping('wifi'); // throws DatabaseException('category_in_use') if referenced

// 5. Super Admin: Pin management & expandable campus bounds
const imageUrl = await pinService.uploadPinImage(file, 'pin_block_5');
await pinService.deletePresetPin('pin_old_shed');
await pinService.updateCampusBounds({ minLat: 2.339, maxLat: 2.3435, minLng: 111.841, maxLng: 111.851 });

// 6. Admin Sign-Up (`register-admin`) & Super Admin Account Management (`admin-accounts`)
await accountService.registerAdminAccount({
  email: 'newstaff@uts.edu.my',
  password: 'Password123!',
  displayName: 'New Staff',
  requestedDepartment: 'facilities',
}); // creates pending admin (role = 'admin', department = null)

const accounts = await accountService.listAllAccounts();
await accountService.assignAdminDepartment(adminUserId, 'facilities'); // or null to unassign (admin role only)
await accountService.sendAccountRecoveryEmail('student@student.uts.edu.my');
const unsubProfiles = accountService.subscribeToProfiles((evt) => {
  // live alerts when new unassigned admins sign up
});

// 7. Leaderboards (Admin rankings accessible to both admin & super_admin)
const adminRanks = await leaderboardService.getAdminRankings('monthly', 10);
const studentRanks = await leaderboardService.getUserRankings('monthly', 10);

// 8. Chat, Staff-Initiated Student Support & Moderation
const deptThreads = await chatService.getDepartmentStudentChats(); // Super Admin can pass a department key
const studentThread = await chatService.getOrCreateStudentChannel(studentId, 'facilities');
const peerMap = await chatService.getChannelMemberIds(staffChannelIds);
await chatService.deleteMessage(messageId); // Admin: community only; Super Admin: community + user_admin
```

## 3. Deploying `website/` to Vercel (`campussafe.git`)

Vercel deploys from `https://github.com/Casterk017/campussafe.git`, which contains **only** the `website/` folder at its root.

```bash
# One-time remote setup from the monorepo root:
git remote add campussafe https://github.com/Casterk017/campussafe.git

# Push committed changes under website/ to Vercel:
git subtree push --prefix=website campussafe main
```

In Vercel, keep **Root Directory** empty / `./` and configure `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, and `VITE_MAPS_API_KEY` in Environment Variables.
