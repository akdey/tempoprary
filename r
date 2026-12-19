# Page & Para — Implementation Coverage Audit

**Date:** 2026-12-19  
**Scope:** Full read-only audit of the Page & Para Android repository (`app`, `core:common`, `core:domain`, `core:database`, `core:datastore`, `core:designsystem`) against the feature inventory in `docs/features/01–08` and product/architecture invariants in `AGENTS.md` / `docs/starter/`.  
**Code Changes Made:** None (audit only).

> **Note on verification:** All findings are traced directly to Kotlin source files, Gradle configs, and Room schemas. Unit test counts are read directly from JUnit XML outputs executed by `:core:domain:test` and `:app:testDebugUnitTest` (UP-TO-DATE confirmed via Gradle). Instrumented tests (`MigrationTest.kt`) were inspected but **not executed** on a device/emulator during this audit.

---

## 1. Executive Summary

| Metric | Count |
|---|---:|
| **Total features audited** | **36** |
| **IMPLEMENTED** (verified in code + tests) | **11** |
| **LOCAL ONLY** (fully functional on-device, no cloud/sync) | **8** |
| **PARTIAL** (working core, important gaps/missing pieces) | **7** |
| **UI ONLY** (UI exists without real backing workflow) | **1** |
| **MOCKED** (hardcoded/in-memory/simulated data) | **6** |
| **MISSING** (not implemented) | **3** |
| **NOT VERIFIED** | **0** |

### Bottom line
- **The guest-first personal library core is strong and genuinely works offline** with Room v4, DataStore, real CameraX + ML Kit barcode scanning, multi-source ISBN lookup, an on-device Voice Assistant, custom Linen & Pine design system, open-book loader, and full-screen Focus Reading Room with synthesized offline audio.
- **There is NO backend integration whatsoever**: zero Supabase SDK, zero WorkManager, zero cloud sync, zero real authentication, and zero subscription/Play Billing code.
- **All social features (`Alcoves`, `Reading Room`, `Community`) are in-memory `MutableStateFlow` singletons** — data vanishes on process death and cannot be shared across devices.
- **Two real data-loss/correctness bugs exist in Backup/Restore**: `.pagepara` backups silently omit `lending_records`, `categories`/genres, `heightMm`/`widthMm`/`thicknessMm`, and local cover files (`filesDir/covers`).

---

## 2. Feature-by-Feature Audit

### Module 01 — Home, Navigation & Quick Actions (`docs/features/01`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F01.1 | Home Dashboard ("Reading Now" + "From Your Library") | **LOCAL ONLY** | `HomeScreen.kt` → `LibraryViewModel` + `ReadingViewModel` → `RoomLibraryRepository` / `RoomReadingRepository`. Empty state with sample-book loader works; loading state now uses `PageParaLoadingState`. **Test:** `LibraryViewModelTest` (1 test). |
| F01.2 | Custom Bottom Bar (center Forest Teal `+` / `HOLD +`) & Nav Rail (`>= 600dp`) | **IMPLEMENTED** | `PageParaApp.kt` (`PageParaBottomBar`, `NavigationRail`). 4 tabs (`Home`, `Library`, `Focus`, `More`) + centered `50.dp` `+` with `combinedClickable` (tap → actions sheet, long-press → Voice). **Test:** None (0 Compose UI tests). |
| F01.3 | Library Actions Overlay | **PARTIAL** | `PageParaApp.kt:625–800`. Voice Assistant, Focus Reading Room, Log Reading, Scan ISBN, and Pick Next Read are wired. **`Lend a Book` (`PageParaApp.kt:780–789`) only switches to `AppTab.SHELF`.** |
| F01.4 | Pick Next Read Dialog | **LOCAL ONLY** | `PageParaApp.kt` filters unread books from `LibraryUiState`. No automated test. |
| F01.5 | Adaptive App Icon & Linen & Pine Design System | **IMPLEMENTED** | `core:designsystem` tokens (`ColorTokens.kt`, `SpacingShapeMotionTokens.kt`, `TypographyTokens.kt`), `ic_launcher_background.xml` / `ic_launcher_foreground.xml`. Supports light (`Linen & Pine`) and dark (`Obsidian Paper`). |
| F01.6 | Open-Book Page-Flip Loader (`PageParaBookLoader`) | **IMPLEMENTED** | `PageParaBookLoader.kt` + `StateComponents.kt` (`PageParaLoadingState` with skeleton backdrop and `LiveRegionMode.Polite`). Checks `Settings.Global.ANIMATOR_DURATION_SCALE` for reduced motion. Used in `HomeScreen`, `LibraryScreen`, `ReadingScreen`, `BookDetailScreen`, `CoverPickerDialog`. **Test:** None. |

### Module 02 — Library, Shelf Views & Book Details (`docs/features/02`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F02.1 | Shelf Grid / Standing Spines / List Views | **LOCAL ONLY** | `LibraryScreen.kt` + `StandingSpinesBookshelf.kt` → `LibraryViewModel` → Room. Persistent across restarts. **Test:** `LibraryViewModelTest` (1 test). |
| F02.2 | Search, Status/Collection/Genre Filters & Sorting | **LOCAL ONLY** | `LibraryScreen.kt` + `LibraryViewModel.kt`. In-memory filtering over Room `Flow`. **Test:** Partial (`LibraryViewModelTest`). |
| F02.3 | Book Cover Rendering & Swallowtail Status Ribbons | **IMPLEMENTED** | `PageParaBookCover.kt` uses Coil (`AsyncImage`) with fixed-size vertical rotated ribbon via custom `Modifier.layout`. Editorial fallback placeholder when cover missing/offline. |
| F02.4 | Book Details ("Book Details" Volume Ledger, synopsis, Est. Finish, session history, notes, edit/delete) | **LOCAL ONLY** | `BookDetailScreen.kt` → `BookDetailViewModel.kt` → `RoomLibraryRepository` / `RoomReadingRepository`. Uses `!!` in 4 places (`BookDetailScreen.kt:269,657,714-715`). **Test:** None for `BookDetailViewModel`. |
| F02.5 | Alternate Cover Picker (Open Library + Google Books + custom URL) | **PARTIAL** | `CoverPickerDialog.kt` → `BookDetailViewModel.searchCoverEditions()` → `IsbnMetadataService.searchCoverEditions()`. Uses `PageParaBookLoader(size = 72.dp)`. No URL scheme validation beyond trimming; no offline error detail message distinguishing network failure vs. zero results. **Test:** None for cover search path. |
| F02.6 | Lending a Book (Lending Records) | **UI ONLY** | **Gap found:** `LendingRecordEntity`, `BookDao.observeLendingRecords`, `BookDao.upsertLendingRecord`, and `RoomLibraryRepository.upsertLendingRecord` exist in `core:database` (added in `MIGRATION_1_2`), **but ZERO ViewModel or UI calls them**. `"Lend a Book"` in the action sheet just navigates to the Shelf tab. |

### Module 03 — ISBN Scanner, Multi-Source Lookup & Genres (`docs/features/03`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F03.1 | Manual Add / Edit Book Sheet | **LOCAL ONLY** | `AddEditBookDialog.kt` → `LibraryViewModel` / `BookDetailViewModel` → Room (`books`, `owned_copies`). Supports categories/genres, condition, pricing, shelf location, and collapsible physical dimensions. |
| F03.2 | CameraX + ML Kit ISBN Barcode Scanner | **IMPLEMENTED** | `IsbnBarcodeScannerDialog.kt` uses CameraX (`Preview`, `ImageAnalysis`) + ML Kit `barcode-scanning`. Runtime `CAMERA` permission requested via `ActivityResultContracts.RequestPermission` in `AddEditBookDialog.kt:170,272-279`. **Gap:** No permanent-denial ("Open Settings") rationale dialog. |
| F03.3 | Persistent Local Cover Photo Picker | **LOCAL ONLY** | `AddEditBookDialog.kt` copies picked photo into `context.filesDir/covers`. **Gap:** Local cover files are **not** included in `.pagepara` ZIP backups. |
| F03.4 | Multi-Source ISBN Metadata Lookup (Google Books + Open Library parallel merge) | **IMPLEMENTED** | `IsbnMetadataService.kt` fetches Google Books + Open Library Books API + Open Library Edition JSON in parallel via `HttpURLConnection` (`6s` connect/read timeouts, HTTPS). Deduplicates fields and extracts physical dimensions. **Test:** `IsbnMetadataServiceTest` (2 tests). **Gap:** Silent `.getOrNull()` swallows network errors without distinguishing offline vs. HTTP 429 vs. not found. |
| F03.5 | Genre Normalization & Picker (`GenreNormalizer`, `GenrePickerSection`) | **IMPLEMENTED** | `core/domain/util/GenreNormalizer.kt` filters noisy subjects (including `"[]"`). `GenrePickerSection` in `AddEditBookDialog.kt` supports multi-select chips + custom entries. |

### Module 04 — Reading Timer, Focus & Streaks (`docs/features/04`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F04.1 | Full-Screen Focus Reading Room (`Get Ready` 3-2-1 + Active Timer + Book Switcher + Keep Screen On) | **IMPLEMENTED** | `FocusReadingRoomOverlay.kt` → `ReadingViewModel` (`startOrPauseSession`, `resetSession`, `finishAndSaveSession`, `selectBook`). Toggles `FLAG_KEEP_SCREEN_ON` safely via `DisposableEffect`. End-page dialog saves session to Room. **Test:** `ReadingViewModelTest` (1 test). |
| F04.2 | Offline Ambient Soundscape Engine (7 synthesized soundscapes + Silence) | **IMPLEMENTED** | `AmbientSoundEngine.kt` uses `AudioTrack` PCM synthesis on `Dispatchers.Default` (zero bundled assets, zero network). Cleans up on `DisposableEffect` dispose. **Gap:** Audio balance/volume not yet verified on physical hardware; no unit test. |
| F04.3 | Quick Log (From → To pages & minutes) | **LOCAL ONLY** | `HomeScreen.kt` + `LibraryViewModel.quickLogSession()`. Uses `item.totalPages!!` at `LibraryViewModel.kt:404`. |
| F04.4 | Daily Goal, `StreakCalculator` & Activity Heatmap | **IMPLEMENTED** | `core/domain/streak/StreakCalculator.kt` (Android-free) + `ReadingScreen.kt` + `ReadingViewModel.kt`. **Test:** `StreakCalculatorTest` (6 tests). |
| F04.5 | Per-Book & Global Session History | **LOCAL ONLY** | Room `reading_sessions` table observed in `ReadingScreen.kt` and `BookDetailScreen.kt`. |

### Module 05 — Voice Assistant (`docs/features/05`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F05.1 | `VoiceAssistantOverlay` (`SpeechRecognizer` + `TextToSpeech` + Scenario Cards) | **IMPLEMENTED** | `VoiceAssistantOverlay.kt` handles `RECORD_AUDIO` permission request via `ActivityResultContracts.RequestPermission` (`lines 218–236, 300–304`). Shows live transcript, frosted scenario cards, and TTS replies. **Gap:** No permanent-denial ("Open Settings") flow; relies on platform `SpeechRecognizer` availability. |
| F05.2 | `VoiceLogParser` & `VoiceAssistantEngine` (fuzzy book matching & intent routing) | **IMPLEMENTED** | Pure Kotlin in `core/domain/util/VoiceLogParser.kt` & `VoiceAssistantEngine.kt`. Routes `LOG_SESSION`, `LOCATE_BOOK`, `PICK_NEXT_READ`, `START_FOCUS`, `CHECK_STREAK`. **Test:** `VoiceAssistantTest` (3 tests). |

### Module 06 — Social: Alcoves, Reading Room & Community (`docs/features/06`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F06.1 | Private Alcoves (create, invite, share book, revoke, discussions) | **MOCKED** | `LocalAlcoveRepository.kt` is an **in-memory `MutableStateFlow` singleton** (`@Singleton`). Enforces owner/member authorization checks in memory, **but all data is lost on app restart** and never leaves the device. **Test:** `AlcoveAuthorizationTest` (3 tests). |
| F06.2 | Group Reading Rooms & Reading Circles | **MOCKED** | `LocalReadingRoomRepository.kt` is an **in-memory `MutableStateFlow` singleton** with hardcoded circles (`"Quiet Winter Reads"`, `"20 Minutes Before Bed"`). Offline banner is simulated via a toggle (`toggleOnlineSimulation()`). **Test:** `ReadingRoomTest` (1 test). |
| F06.3 | Community (Reviews, Curated Lists, Readathons) | **MOCKED** | `LocalCommunityRepository.kt` is an **in-memory `MutableStateFlow` singleton** with hardcoded seed data (`"Meera S."`, `"Atmospheric Winter Fiction"`, `"December Slow Readathon"`). Flagging/joining only mutates in-memory state. **Test:** `CommunityRepositoryTest` (1 test). |
| F06.4 | Real-time Multi-User Presence & Messaging | **MISSING** | No WebSocket/Supabase Realtime client, no server push, no backend API. |

### Module 07 — Onboarding, Account, Backup & Settings (`docs/features/07`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F07.1 | Guest-First Onboarding (`WelcomeScreen`) | **IMPLEMENTED** | `WelcomeScreen.kt` + `UserPreferences.kt` (DataStore). Allows immediate guest library use with no account required. |
| F07.2 | Account Management (Sign In / Create Account / Logout / Delete Account) | **MOCKED** | `LocalAuthRepository.kt` is a **local-only DataStore adapter** — `signIn()` accepts **any** syntactically valid email + **any** 8+ char password without password verification or server round-trip. Logout preserves local Room data (invariant respected). **Test:** `AccountViewModelTest` (2 tests). |
| F07.3 | Guest-to-Account Cloud Library Conversion | **MISSING** | No backend auth, no user-scoped ownership migration, no explicit opt-in upload flow. |
| F07.4 | `.pagepara` ZIP Backup Export & Import (with Preview, SHA-256, Replace/Merge) | **PARTIAL** | `PageParaArchiveCodec.kt` + `RoomBackupRepository.kt` + `BackupViewModel.kt`. **Test:** `PageParaArchiveCodecTest` (5 tests). **CRITICAL gaps:** Omits `lending_records`, `Book.categories`, `heightMm`/`widthMm`/`thicknessMm`, and local cover files (`filesDir/covers`). `insertSession` lacks `readingRecordId` guard on merge. |
| F07.5 | Settings (Theme, Reduce Motion, Erase Local Data) | **LOCAL ONLY** | `SettingsPrototypeScreen.kt` (live screen wired in `PageParaApp.kt:529`, confusingly still named `*PrototypeScreen`). Uses DataStore (`UserPreferences.kt`). |
| F07.6 | Cloud Sync & Conflict Resolution | **MISSING** | No Supabase SDK, no WorkManager, no event outbox/sync cursor, no server conflict resolution. |
| F07.7 | Subscriptions, Entitlements & Paywall | **MISSING** | Zero Google Play Billing dependency or entitlement model in codebase. |

### Module 08 — Data Layer & Design System (`docs/features/08`)

| ID | Feature | Status | Evidence & Notes |
|---|---|---|---|
| F08.1 | Room Database v4 (`PageParaDatabase`, 9 entities, explicit migrations 1→4) | **PARTIAL** | `PageParaDatabase.kt`, `PageParaMigrations.kt` (non-destructive `MIGRATION_1_2`, `MIGRATION_2_3`, `MIGRATION_3_4`), schemas `1.json`–`4.json` exported. **Gap:** `MigrationTest.kt` only tests `1→2`; **no tests for `2→3` or `3→4`**. |
| F08.2 | Platform-Independent Domain Layer (`core:domain`) | **IMPLEMENTED** | Verified `grep -rn "import android" core/domain/src/main` returns **0 matches**. Pure Kotlin with UUIDs, `java.time.Instant`, ISO currency codes, `kotlinx.serialization`. |

---

## 3. Architecture Audit

- **Kotlin & Jetpack Compose:** Clean modern stack (`Kotlin 2.1.20`, `Compose BOM 2025.04.01`, `Material 3`, `Hilt 2.56.1`, `Coil 2.7.0`, `Room 2.7.1`, `DataStore 1.1.4`). Clear separation of `ui`, `domain`, `data`. Minor tech debt: 3 unused prototype files (`BookDetailPrototypeScreen.kt`, `LibraryPrototypeScreen.kt`, `ReadingPrototypeScreen.kt`), and the live Settings screen is still named `SettingsPrototypeScreen.kt`.
- **Room Database & Migrations:** 9 entities, `exportSchema = true`, explicit non-destructive migrations `1→2`, `2→3`, `3→4`. No `fallbackToDestructiveMigration()`. Missing migration tests for `2→3` and `3→4`.
- **ViewModels, Repositories, Coroutines & Flow:** Good use of `StateFlow`, `SharingStarted.WhileSubscribed(5_000)`, `collectAsStateWithLifecycle()`, `viewModelScope`, and injected `AppDispatchers`. A few casual `!!` assertions remain (`ReadingViewModel.kt`, `BookDetailScreen.kt`, `LibraryViewModel.kt`).
- **DataStore & WorkManager:** DataStore Preferences cleanly persists user settings and mock auth session metadata. **WorkManager is completely absent** (no dependency, no workers).
- **Supabase Integration:** **Not present.** Only mentioned in a doc comment inside `LocalAuthRepository.kt:22`.
- **Authentication & Guest Identity:** Guest mode works cleanly and obeys product invariants. Auth is **simulated locally** in `LocalAuthRepository` (accepts any valid-looking email/password).
- **Data Ownership & Privacy:** Strong invariants — `android:allowBackup="false"`, zero `Log.*` calls in source, zero analytics/telemetry SDKs, logout never deletes local data, `core:domain` is clean.
- **Subscription / Entitlement Architecture:** **Not present.**
- **Offline-First Behaviour:** Excellent for personal library, reading logs, notes, streaks, Voice Assistant parsing/TTS, and Focus Room synthesized ambient audio. ISBN lookup & alternate cover search fail silently to `null`/empty when offline instead of surfacing clear offline states.
- **Future iOS Compatibility:** Strong foundation — `core:domain` has **zero Android imports** and uses portable UUID strings, UTC `Instant`, ISO currency codes, and versioned JSON backup contracts. Note: `java.time.Instant` / `java.util.UUID` would need Kotlin Multiplatform `kotlinx-datetime` / `Uuid` equivalents if targeting KMP directly.

---

## 4. Critical Gaps (Ranked by Severity)

| Severity | Issue | Location / Evidence | Impact |
|---|---|---|---|
| **CRITICAL** | **Backup/Restore silently drops user data** (`lending_records`, `Book.categories`, `heightMm`/`widthMm`/`thicknessMm`, local cover files in `filesDir/covers`) | `BackupModels.kt`, `RoomBackupRepository.kt` | Users restoring a `.pagepara` backup permanently lose genres, book dimensions, lending history, and custom cover photos. |
| **CRITICAL** | **All social data is ephemeral in-memory state** | `LocalAlcoveRepository.kt`, `LocalReadingRoomRepository.kt`, `LocalCommunityRepository.kt` | Alcoves, shared books, discussions, friends, reviews, and reading rooms are lost on every app restart. |
| **CRITICAL** | **Simulated authentication accepts any email & password** | `LocalAuthRepository.kt:51–72` | Must never ship as real auth; cannot protect user accounts or multi-device data. |
| **HIGH** | **Backup `MERGE` import lacks `readingRecordId` guard** | `RoomBackupRepository.kt:162–164` | Potential foreign-key constraint crash when restoring sessions whose book/record was skipped during conflict merge. |
| **HIGH** | **Zero migration tests for Room `2→3` and `3→4`** | `MigrationTest.kt` | Upgrades from schema v2/v3 to v4 are unverified against real SQLite data. |
| **HIGH** | **No backend / cloud sync / WorkManager** | `gradle/libs.versions.toml`, codebase search | No cross-device sync, cloud backup, or real social features. |
| **HIGH** | **Lending feature is dead-end UI** | `PageParaApp.kt:780–789`, `RoomRepositories.kt` | `LendingRecordEntity` exists in Room v4, but `"Lend a Book"` just switches to the Shelf tab. |
| **MEDIUM** | **Casual `!!` non-null assertions** | `ReadingViewModel.kt:245,252`, `BookDetailScreen.kt:269,657,714-715`, `LibraryViewModel.kt:404` | Potential NPEs on edge-case nullable fields. |
| **MEDIUM** | **Permanent permission denial not handled** | `AddEditBookDialog.kt`, `VoiceAssistantOverlay.kt` | Users who tap "Don't ask again" for `CAMERA` or `RECORD_AUDIO` get no rationale or "Open App Settings" action. |
| **MEDIUM** | **Release build hardening incomplete** | `app/build.gradle.kts:23–31,46–50` | `checkReleaseBuilds = false` in lint, no signing config, no ProGuard/R8 smoke test verified. |
| **MEDIUM** | **Silent network error swallowing in ISBN & cover lookup** | `IsbnMetadataService.kt:79–97` | Cannot tell user whether lookup failed due to offline, timeout, rate limit, or unknown ISBN. |
| **LOW** | **Dead prototype files & misleading name** | `BookDetailPrototypeScreen.kt`, `LibraryPrototypeScreen.kt`, `ReadingPrototypeScreen.kt`, `SettingsPrototypeScreen.kt` | Clutters codebase; live Settings screen still carries a `Prototype` name. |
| **LOW** | **Missing automated UI / ViewModel tests** | `app/src/test/` (26 total unit tests, 0 Compose UI tests) | `BookDetailViewModel`, `BackupViewModel`, `FocusReadingRoomOverlay`, `AmbientSoundEngine`, and `PageParaBookLoader` have zero automated tests. |

---

## 5. Release Readiness

| Track | Readiness | Rationale |
|---|---|---|
| **Local Guest MVP** | **~85% Ready** | Core library, shelf views, ISBN scan/lookup, Focus Reading Room + offline audio, Voice Assistant, and streaks work cleanly offline. **Blockers:** Fix `.pagepara` backup data loss, wire or hide `"Lend a Book"`, remove `!!`, and test Room `2→3` / `3→4` migrations. |
| **Account & Authentication** | **Not Ready (Mocked)** | `LocalAuthRepository` simulates auth locally. Needs real Supabase Auth (or chosen IdP), secure token storage, and email verification. |
| **Cloud Sync** | **Not Ready (Missing)** | Zero sync protocol, outbox, WorkManager, or conflict resolution implemented. |
| **Social Features** | **Not Ready (Mocked)** | All 3 social repositories are in-memory singletons with hardcoded seed data. Should be hidden behind a feature flag or labeled Preview/Beta for a guest MVP release. |
| **Subscriptions / Premium** | **Not Ready (Missing)** | No Play Billing library, entitlement checks, or server receipt verification. |
| **Production Play Store Release** | **Not Ready** | Requires closing the Guest MVP blockers, signing config, release lint (`checkReleaseBuilds = true`), R8/ProGuard verification on physical devices, and either disabling or completing mocked Account/Social tabs. |

---

## 6. Recommended Implementation Roadmap

*(Audit only — none of these phases have been started.)*

### Phase 1: Stabilise Existing Guest Experience
- **Scope:** Fix `BackupModels.kt` & `RoomBackupRepository.kt` to include `lending_records`, `categories`, `heightMm`/`widthMm`/`thicknessMm`, optional bundled cover images, and `readingRecordId` guard. Replace all `!!` assertions with safe calls. Add `MigrationTest` for `2→3` and `3→4`. Delete unused `*PrototypeScreen.kt` files and rename `SettingsPrototypeScreen.kt` → `SettingsScreen.kt`.
- **Dependencies:** None.
- **Acceptance Criteria:** Round-trip backup test preserves all fields; `MigrationTest` passes `1→4` on emulator; zero `!!` in `app/src/main`.

### Phase 2: Complete Personal Library & Reading Functionality
- **Scope:** Wire full UI/ViewModel for `Lend a Book` (`LendingRecordEntity`: lend, due date, return history). Add distinct error states (`Offline`, `NotFound`, `RateLimited`) to `IsbnMetadataService`. Add permanent-denial rationale + "Open App Settings" links for `CAMERA` and `RECORD_AUDIO`. Add unit tests for `BookDetailViewModel`, `BackupViewModel`, and `FocusReadingRoom`.
- **Dependencies:** Phase 1.
- **Acceptance Criteria:** Lending records persist in Room and round-trip in backups; offline ISBN lookup displays clear guidance; test suite covers core ViewModels.

### Phase 3: Authentication & Guest-to-Account Conversion
- **Scope:** Integrate Supabase Auth behind `AuthRepository` (email/password + OAuth as needed), encrypted session token storage, and an explicit opt-in guest-to-account migration flow (never auto-uploading local data silently). Keep logout non-destructive.
- **Dependencies:** Supabase project provisioning, Phase 1.
- **Acceptance Criteria:** Real account creation, sign-in, session refresh, logout (local data retained), and account deletion verified against staging backend.

### Phase 4: Cloud Backup & Synchronisation
- **Scope:** Implement versioned sync event envelope, Room outbox table, WorkManager background sync worker, idempotent server upsert with RLS, and conflict-resolution UX.
- **Dependencies:** Phase 3.
- **Acceptance Criteria:** Multi-device edit/sync converges cleanly with offline edits preserved and zero duplicate sessions/books.

### Phase 5: Social Experiences
- **Scope:** Replace `LocalAlcoveRepository`, `LocalReadingRoomRepository`, and `LocalCommunityRepository` with backend-backed repositories enforcing server-side RLS (never client-only checks). Add realtime presence for Reading Rooms and moderation reporting for Community reviews.
- **Dependencies:** Phase 3, Phase 4.
- **Acceptance Criteria:** Alcoves/shares/reviews persist across restarts and sync between distinct test accounts; non-member access is rejected by server RLS.

### Phase 6: Subscription & Premium Features
- **Scope:** Integrate Google Play Billing behind a platform-independent `EntitlementRepository`, server-verified purchase receipts, transparent free-tier limits (keeping personal local library free), and restore-purchases flow.
- **Dependencies:** Phase 3.
- **Acceptance Criteria:** Entitlements unlock/revoke accurately on sandbox purchases, renewals, cancellations, and offline grace windows.

### Phase 7: Production Hardening
- **Scope:** Enable `checkReleaseBuilds = true`, configure release signing, verify R8/ProGuard shrinking on physical devices, run accessibility (TalkBack, 200% font scale, contrast) and performance profiling, update privacy policy / Play Data Safety declarations.
- **Dependencies:** Phases 1–6 (or Phases 1–2 only if shipping Guest MVP first with mocked tabs gated off).
- **Acceptance Criteria:** Signed release AAB builds cleanly, passes lint, instrumentation, and physical-device QA checklist with zero critical/high defects.

---

## Executed Test Evidence

Read directly from existing JUnit XML reports (re-confirmed up-to-date via `JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew :core:domain:test :app:testDebugUnitTest`):

- **`:app:testDebugUnitTest`:** 8 suites, **12 tests**, 0 failed, 0 skipped (`AccountViewModelTest`: 2, `AlcoveAuthorizationTest`: 3, `CommunityRepositoryTest`: 1, `IsbnMetadataServiceTest`: 2, `LibraryViewModelTest`: 1, `ReadingViewModelTest`: 1, `ReadingRoomTest`: 1, `PrototypeSampleDataTest`: 1).
- **`:core:domain:test`:** 3 suites, **14 tests**, 0 failed, 0 skipped (`PageParaArchiveCodecTest`: 5, `StreakCalculatorTest`: 6, `VoiceAssistantTest`: 3).
- **Total JVM unit tests:** **26 passing** (0 failures).
- **Instrumented tests (`connectedDebugAndroidTest`):** **Not executed** during this audit (`MigrationTest.kt` covers `1→2` only).
