# CampusSafe Mobile App (`Android/`)

Flutter (Android) student mobile application for the **UTS Campus Safety & Incident Reporting System**.

---

## 1. Local Setup

1. **Configure Supabase credentials:** Copy `Android/.env.example` → `Android/.env` and fill in:
   ```env
   SUPABASE_URL=https://<project-ref>.supabase.co
   SUPABASE_ANON_KEY=<your-anon-public-key>
   ```
   *(Use the base URL without `/rest/v1/`, and double-check the exact key names.)*
2. **Configure Google Maps Android API key:** Add your key to `Android/android/local.properties` (ignored by Git):
   ```properties
   MAPS_API_KEY=<your-google-maps-android-key>
   ```
3. **Install dependencies & run on an Android emulator or device:**
   ```bash
   cd Android
   flutter pub get
   flutter run -t lib/UserDashboard/UserDashboard.dart
   ```
   In Android Studio, set the run configuration's Dart entrypoint to `lib/UserDashboard/UserDashboard.dart`.

---

## 2. Key Student App Features

- **Authentication & Profile Photos:** Student sign-in, self-registration, password recovery, display name/alias editing, and camera/gallery **profile picture** upload, preview & removal (`profile-avatars` bucket + SQLite v2 avatar cache).
- **Home Dashboard & Emergency Help:** Live campus GPS location controller, interactive campus map preview, recent report card, and an **Emergency / Safety Help** sheet with confirmed phone dialer actions.
- **Incident Reporting & Evidence Preview:** Camera & gallery multi-photo attachments with pre-submit **photo review previews**, preset pin location banner & building photos, editable location details, and on-demand GPS verification.
- **My Reports & Offline Outbox Panel:** Report overview metrics, newest-first paginated history, and a dedicated **Offline Outbox panel** (`student_outbox_panel.dart`) displaying queued/failed offline reports with duplicate-safe review & manual retry controls.
- **Real-Time & Offline-Queued Chat:** Two-mode chat (**Community** + **Department Support**), unread room badges, sender blocking, message flagging, and an **offline chat outbox** (`student_chat_outbox.dart`) that queues unsent messages locally and flushes on reconnect.
- **In-App Notifications & Live Popups:** Account-scoped report status notifications page (`student_notifications_page.dart`) with read/unread tracking, bottom-navigation badges, and **real-time notification popups** (floating in-app Material 3 banner + native Android OS heads-up notifications via `flutter_local_notifications`) for newly arriving report status/staff note updates and incoming chat messages (suppressed while viewing that chat room, with zero startup spam).
- **Podium Leaderboard & Offline Cache:** Monthly & All-Time Top-20 rankings with podium medals, personal rank outside Top 20, and local caching (`student_leaderboard_cache.dart`) for offline viewing.
- **Localization & Theme:** English (`en`), Bahasa Melayu (`ms`), and Chinese (`zh`) UI localization (`locale_controller.dart`) plus light/dark theme support.

---

## 3. Module Layout

- `lib/UserDashboard/` — Student shell & bottom navigation, auth screens, Home dashboard & safety help, Edit Profile & avatar gateway, report submission & evidence preview, My Reports & offline outbox panel, notifications & unread badges, podium leaderboard & cache, two-mode chat & chat outbox, and language/theme settings.
- `lib/Map/` — Interactive UTS campus Google Map, 19 preset campus pins, pin detail & quick-report sheet, local building photo cache (`campus_location_image_cache.dart`), privacy-safe pin report summaries, and GPS bounds camera handling.
- `lib/Report/` — Incident submission form models/logic loading dynamic active categories and multi-photo uploads.
- `lib/Database/` — Standardized Supabase Dart wrapper services plus the **SQLite offline cache & guarded FIFO pending report outbox** (`lib/Database/local/`). See [`lib/Database/README.md`](lib/Database/README.md).

---

## 4. Running Tests & Building Release APK

```bash
# Run full unit & widget test suite (SQLite offline cache, chat outbox, avatars, notifications, UI & map tests)
flutter test

# Build release APK for GitHub Releases (linked from the Website `/` landing page)
flutter build apk --release -t lib/UserDashboard/UserDashboard.dart
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`. Upload it as `app-release.apk` under **GitHub Releases** on `Casterk017/Mobile-App-Development-Assignment-Group-12` so the web landing page's **Download Android App** button serves the latest build automatically.
