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

## 2. Module Layout

- `lib/UserDashboard/` — Student sign-in, self-registration, password recovery, dashboard overview, paginated report history, Top-20 + personal rank leaderboard, and two-mode chat (Community + Department Admin support).
- `lib/Map/` — Interactive UTS campus Google Map, 19 preset campus pins, privacy-safe pin report summaries, and on-demand GPS capture.
- `lib/Report/` — Incident submission form loading dynamic active categories and multi-photo attachments.
- `lib/Database/` — Standardized Supabase Dart wrapper services plus the opt-in **SQLite offline cache & FIFO pending report outbox** (`lib/Database/local/`). See [`lib/Database/README.md`](lib/Database/README.md).

---

## 3. Running Tests & Building Release APK

```bash
# Run unit & SQLite offline cache tests
flutter test

# Build release APK for GitHub Releases (linked from the Website `/` landing page)
flutter build apk --release
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`. Upload it as `app-release.apk` under **GitHub Releases** on `Casterk017/Mobile-App-Development-Assignment-Group-12` so the web landing page's **Download Android App** button serves the latest build automatically.
