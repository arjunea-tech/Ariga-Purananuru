# Azhagu Tamil: Flutter student app

The student mobile app, replacing the Ionic/Capacitor APK built from `../mobile`.
The website (landing page, store, admin and super admin) stays in `../mobile` and is not affected.

- Package ID `com.macvel.azhagutamil`, the same as the Ionic APK, so it can ship as an update to the same Play Store listing. Sign it with the **same keystore**.
- Students only. A non-student login is rejected, as on the web student login.

## Run

```powershell
cd app_flutter
flutter pub get

# Against the local Laravel API (default for web/desktop)
flutter run

# Against the local Laravel API from the Android emulator
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api

# Against the live API
flutter run --dart-define=API_BASE_URL=https://azhagutamil.com/api

# Build a release APK for the live API
flutter build apk --release --dart-define=API_BASE_URL=https://azhagutamil.com/api
```

Checks: `flutter analyze` and `flutter test`.

## Structure

```
lib/
  main.dart, app.dart          ProviderScope + MaterialApp.router
  core/
    config/env.dart            API_BASE_URL (dart-define)
    network/api_client.dart    Dio: Bearer token + X-Tenant-Code, 401 → sign out
    network/api_exception.dart Laravel error → message
    storage/session_storage.dart  token/tenant/user in secure storage
    router/app_router.dart     go_router, auth redirect, 6-tab shell
    theme/app_theme.dart       colours + Baloo Thambi 2 font
  features/
    auth/                      login, signup, AuthController (Riverpod)
    shell/tabs_shell.dart      bottom navigation
    home, learn, practice, progress, store, profile, splash
  shared/widgets/
```

State: Riverpod. Routing: go_router. HTTP: Dio.

## Porting plan (from `../mobile/src/app`)

| Tab / feature | Angular source | API |
|---|---|---|
| Home | `kids-dashboard` | `GET /student/dashboard` |
| Learn | `learn-modules`, `course-player`, `kids-lesson-player` | `GET /courses/{id}/player-structure`, `POST /chapters/{id}/complete` |
| Practice | `games-hub`, `practice-engine`, `activity-engine/*` (~35 games) | `GET /activities`, `GET /practice-words`, `GET /yappu-seer-words` |
| Assessments | `assessment-player` | `GET /assessments/{id}`, `POST /assessments/{id}/submit` |
| Progress | `student-progress` | `GET /users/{id}/courses/{id}/progress` |
| Store | `store`, `course-details` | `GET /store/courses`, `POST /payment/order`, `POST /payment/verify` (Razorpay) |
| Profile | `student-profile` | `PUT /profile`, `POST /student/reset-progress` |
| Streak / XP | `study-time`, `audio.service` | `POST /student/record-activity` |

Lesson content is Editor.js JSON and needs a block renderer.

## Notes

- The font is fetched at runtime by `google_fonts`. Bundle it under `assets/fonts/` before release so the first launch works offline.
- `android/app/build.gradle.kts` pins `ndkVersion` to the NDK installed on the dev machine.
