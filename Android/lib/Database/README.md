# Android Database Module (`Android/lib/Database/`)

Standardized Supabase wrapper services plus an opt-in **SQLite Offline Cache & Pending Report Outbox** (`Android/lib/Database/local/`) for the Flutter mobile app. UI modules (`UserDashboard/`, `Map/`, `Report/`) should call these wrappers instead of querying Supabase directly.

## 1. Local Setup

1. Copy `Android/.env.example` → `Android/.env` and fill in `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
2. Ensure `.env` is listed under `flutter.assets` in `pubspec.yaml` (or pass credentials via `DatabaseConfig.initializeWithCredentials(...)`).
3. Initialize once in `main()`:

```dart
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseConfig.initialize();
  runApp(const MyApp());
}
```

## 2. Quick Usage by Module

### Map (`@HamsterSaMe`)
```dart
final pinService = PinService();
final pins = await pinService.getPresetPins();
final summaries = await pinService.getPinReportSummaries();
final bounds = await pinService.getCampusBounds();
```

### Reporting (`@wongenxi`)
```dart
final categoryService = CategoryService();
final categories = await categoryService.getActiveReportCategories();

final reportService = ReportService();
final created = await reportService.submitReport(
  pinId: 'pin_block_5',
  categoryKey: 'facilities',
  title: 'Loose handrail',
  location: 'UTS Block 5 · South stairs',
  description: 'Lower bracket is loose.',
  reporterLat: 2.340639,
  reporterLng: 111.844194,
  attachments: [ReportAttachmentUpload(fileName: 'photo.jpg', bytes: imageBytes)],
);
```

### UserDashboard (`@KaiSheng1030`)
```dart
// Profile avatar upload / remove (uploads to `profile-avatars/{userId}/`, <= 5 MB jpg/png/webp)
final auth = AuthService();
final updatedProfile = await auth.uploadProfileAvatar(
  bytes: imageBytes,
  fileName: 'avatar.jpg',
  contentType: 'image/jpeg',
);
// updatedProfile.avatarUrl holds the public URL; call removeProfileAvatar() to clear.

// Paginated report history (defaults to latest 10, newest first)
final page = await ReportService().getMyReports(limit: 10, offset: 0);
// page.items, page.totalCount, page.hasMore

// Leaderboard (Top 20 + logged-in student's own rank even outside Top 20)
final leaderboard = LeaderboardService();
final top20 = await leaderboard.getStudentLeaderboard(DbRankingPeriod.monthly);
final myRank = await leaderboard.getMyStudentRank(DbRankingPeriod.monthly);

// Chat (strictly 2 mobile options: Community OR 1 of 4 Admin Departments)
final chat = ChatService();
final community = await chat.getCommunityChannel();
final facilitiesChat = await chat.getOrCreateDepartmentChat(AdminDepartment.facilities);
final messages = await chat.getMessages(community.id);
```

## 3. Offline SQLite Cache & Pending Report Outbox (`local/`)

Supabase remains the authority for auth roles, RLS, `is_gps_verified`, `contribution_events` points, and signed photo URLs. When offline, `OfflineCacheService` and `OfflineSyncService` provide stale-while-revalidate reads and FIFO report queueing backed by `campus_safety_cache.db`:

```dart
final offlineCache = OfflineCacheService();
final offlineSync = OfflineSyncService(cacheService: offlineCache);

// Stale-while-revalidate reads (returns `isFromCache` & `syncedAt`)
final pinsResult = await offlineCache.getPresetPins();
final reportsResult = await offlineCache.getMyReportsPage(userId: currentUserId);
final chatResult = await offlineCache.getChannelMessages(
  userId: currentUserId,
  channelId: community.id,
  channelType: ChatChannelType.community,
);

// Submit online or automatically queue offline (copies photos to app-private storage)
final outcome = await offlineSync.submitReportOrQueue(
  reporterId: currentUserId,
  pinId: 'pin_block_5',
  categoryKey: 'facilities',
  title: 'Loose handrail',
  location: 'UTS Block 5 · South stairs',
  description: 'Lower bracket is loose.',
  reporterLat: 2.340639,
  reporterLng: 111.844194,
  attachments: [ReportAttachmentUpload(fileName: 'photo.jpg', bytes: imageBytes)],
);
if (outcome.isQueuedOffline) {
  // Show "Queued offline" badge; `outcome.queuedDraft!.wasInCampusAtCapture`
  // preserves capture-time GPS bounds check for display.
}

// Flush FIFO outbox on connectivity restore or manual retry (locked against double-submit)
final summary = await offlineSync.flushPendingReports(currentUserId);
```

- **Privacy & Sign-Out Hygiene:** `AuthService.signOut()` and `signOutLocalSession()` automatically wipe `cached_profile` (including any `avatar_local_path` file on disk), `cached_reports` (cascading `cached_report_updates`), `cached_messages`, and `pending_reports` (including local photo files) for the signed-out user whenever SQLite is open, while preserving shared campus reference tables (`cached_pins`, `cached_campus_settings`, `cached_categories`).
- **Offline Avatar & Profile Sync:** `cached_profile` (SQLite schema v2, upgraded automatically via `onUpgrade`) stores `avatar_url` and optional `avatar_local_path`. Use `updateCachedProfileAvatar(...)` or `updateCachedStudentProfile(profile)` right after profile/avatar changes to keep local SQLite in sync immediately.
- **Guarded Safe-Mode Outbox (`OfflineSyncService(safeMode: true)`):** Used by `StudentOfflineServices.device()` to guard against account switches (`currentUserId`), background sends (`canSendNow` + `onlineProbe`), and ambiguous network timeouts (`needsSubmissionCheck` / `confirmedReportId` / `PendingReportQueue.retryAfterReview(...)`), preventing accidental duplicate submissions.
- **Additional Cache Helpers (`OfflineCacheService`):** Supports `replaceReportsSnapshot(userId, reports)`, `cachedChannelId(...)`, `removeCachedMessage(userId, messageId)`, and `removeCachedSender(userId, senderId)` to keep cached views consistent with deletes, refreshes, and blocked senders.
- **Scope Guard:** Admin-only queues, moderation flags, and `admin_super_admin` channels are never cached in SQLite.
- **Retention Caps:** `cached_messages` keeps the latest 100 messages per channel; `cached_reports` retains all unresolved reports (`pending`, `in_progress`) plus the latest 20 resolved/rejected reports.

## 4. Error Handling

All wrappers throw `DatabaseException` with a machine-readable `code` and user-friendly `message`:

```dart
try {
  await AuthService().signIn(email: email, password: password);
} on DatabaseException catch (e) {
  debugPrint('${e.code}: ${e.message}');
}
```
