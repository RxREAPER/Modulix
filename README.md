<div align="center">

# Modulix

### Offline-First NEET-PG & MBBS Study Companion, Planner, and Focus Engine

[![Flutter CI](https://github.com/RxREAPER/Modulix/actions/workflows/ci.yml/badge.svg)](https://github.com/RxREAPER/Modulix/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/RxREAPER/Modulix?label=Release&color=059669&style=flat-square)](https://github.com/RxREAPER/Modulix/releases/tag/v1.41.0)
[![Android APK](https://img.shields.io/badge/Download-Universal%20APK%20(v1.41.0)-0284c7?style=flat-square&logo=android&logoColor=white)](https://github.com/RxREAPER/Modulix/releases/download/v1.41.0/modulix-v1.41.0.apk)
[![Web Portal](https://img.shields.io/badge/Portal-modulix.pages.dev-6366f1?style=flat-square&logo=cloudflare&logoColor=white)](https://modulix.pages.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-eab308?style=flat-square)](LICENSE)

[**Download Universal APK (`v1.41.0`)**](https://github.com/RxREAPER/Modulix/releases/download/v1.41.0/modulix-v1.41.0.apk) · [**Web Portal**](https://modulix.pages.dev) · [**Release Notes**](https://github.com/RxREAPER/Modulix/releases/tag/v1.41.0) · [**Documentation Index**](docs/features/README.md)

</div>

---

Modulix is a local-first medical study planner, syllabus tracker, and focus companion built for **NEET-PG**, **INI-CET**, and **MBBS** preparation. Every study session, syllabus completion, and task mutation persists immediately to local SQLite and preferences with zero network dependency, while optional background synchronization keeps an authorized account backed up via Supabase.

---

## Ecosystem Architecture

```mermaid
flowchart LR
    subgraph Mobile ["Android App (Flutter 3.47+ · Riverpod · GoRouter)"]
        UI["5-Tab Navigation Shell<br/>Home · Library · Focus · Progress · Profile"]
        DB["Local Persistence<br/>SQLite v10 (modulix.db) + SharedPreferences"]
        Outbox["Sync Outbox & DLQ<br/>Single-Active-Device Lease"]
        UI --> DB --> Outbox
    end

    subgraph Cloud ["Cloud Backend (Supabase)"]
        PG["PostgreSQL + Row-Level Security"]
        Auth["GoTrue Auth & Realtime"]
        Leaderboard["Session-Derived Leaderboard RPC"]
    end

    subgraph Web ["Portal & Distribution"]
        Portal["React + Vite Portal<br/>modulix.pages.dev (Cloudflare Pages)"]
        GH["GitHub Releases<br/>Signed Universal APK (v1.41.0)"]
    end

    Outbox <-->|"TLS · Async Delta Sync"| PG
    UI -.->|"External Browser Update Redirect"| Portal
    Portal -->|"APK Download Link"| GH
    Portal <-->|"Auth · Export · Erasure"| Auth
```

---

## Core Capabilities

| Area | What It Delivers | Primary Modules |
| :--- | :--- | :--- |
| **19-Subject Medical Library** | Complete syllabus across **Edition 8** (`1,558` videos) and **Edition 6.5** (`1,593` videos) with Videos, Q-Banks, Notes, instant search, and bulk unit tracking. | `lib/screens/curriculum/`, `lib/data/` |
| **Projects & Tasks Hub** | Module-paced study schedules and self-study checklists with deadlines, 5:00 AM study-day boundaries (`MetricsService`), inline creation, and Today / Tomorrow / Upcoming / Completed views. | `lib/screens/projects/`, `lib/screens/tasks/` |
| **Focus Timer & Audio Studio** | Pomodoro, count-up stopwatch, and target-bound sessions (`Tasks` & `Projects`) with automatic break transitions, session outcome review, persistent mini-timer, alarm notifications, and synthesized ambient soundscapes. | `lib/screens/timer/`, `lib/widgets/timer/` |
| **Progress, Insights & Leaderboard** | Living hub cards (`_LivingHubStage`), distinct hero centerpieces (`PortfolioHorizonBar`, `TaskChecklistPulse`, `ProjectProgressRibbon`), pure animated bars, tagless 24h `HourlyRhythmCurve`, rest-day-aware consistency heatmap, streamlined `ProjectInsightsPage` & `FocusSessionHistoryPage`, and finalized Leaderboard with floor-grounded `2 | 1 | 3` podium bars, `YearTag` beside users, and zero level badges. | `lib/screens/analytics/`, `lib/widgets/analytics/`, `lib/models/*_analytics.dart` |
| **Home Desk & Personalization** | Study desk clock, reactive Focus stage card, daily study goal ring + opaque circular `GoalTargetDial`, MBBS academic profile (`1st`–`Post-Intern`, 4 exams), `Self-Study` edition option, adaptive `StudyStyleStudioScreen`, and drafting-line inline task creation. | `lib/screens/home/`, `lib/screens/settings/`, `lib/widgets/timer/` |
| **Offline-First Storage & Sync** | Bounded `2 MB` SQLite cache with WAL auto-checkpoint compaction, restore recovery journal, single-active-device cloud lease, JSON backup export/import, and two-step GDPR erasure portal. | `lib/services/database_service.dart`, `sync_service.dart`, `backup_service.dart` |
| **External Update Policy** | Throttled 24-hour GitHub Releases version check with release notes and external browser redirect to `https://modulix.pages.dev` (zero in-app APK installers). | `lib/services/update_service.dart`, `lib/config/app_metadata.dart` |

---

## Repository Map

| Component | Path | Stack / Target |
| :--- | :--- | :--- |
| **Android Mobile Client** | [lib/](lib/), [android/](android/) | Flutter `3.47.4` / Dart `3.13+` (`com.modulix.app`, API 24–36) |
| **Web Portal & Account Hub** | [modulix_landing_page/](modulix_landing_page/) | React 18, TypeScript, Vite, Tailwind CSS (`https://modulix.pages.dev`) |
| **Database Schema & Migrations** | [supabase/migrations/](supabase/migrations/) | PostgreSQL RLS policies, task/project sync, leaderboard RPCs |
| **Syllabus Datasets & Scripts** | [curriculum_data/](curriculum_data/) | Edition 8 & 6.5 definitions and verification scripts |
| **Release & Tooling** | [tool/release.sh](tool/release.sh), [.github/workflows/](.github/workflows/) | Signed APK build, `apksigner` verification, GitHub Release, Cloudflare deploy |
| **Engineering Docs & Ledgers** | [docs/](docs/) | Architecture context, feature specs, verification ledger, checkpoints |

```text
Modulix/
├── .github/                  # CI, APK build, Cloudflare Pages workflows & templates
├── android/                  # Android host, ProGuard/R8 config & Gradle properties
├── assets/                   # Icons, audio tracks, background media & fonts
├── curriculum_data/          # Edition datasets and syllabus verification scripts
├── docs/
│   ├── features/             # Current per-feature engineering contracts
│   ├── ECOSYSTEM.md          # Topology, DB governance, sync & release invariants
│   ├── WORKING_CONTEXT.md    # Concise active codebase state and conventions
│   ├── AGENT_HANDOFF.md      # Cross-agent coordination and status handoff
│   ├── BUILD_CHECKPOINTS.md  # Incremental checkpoints and build manifests
│   └── FEATURE_VERIFICATION.md
├── lib/
│   ├── config/               # AppMetadata (version single source of truth) & Supabase config
│   ├── data/                 # Compiled subject & syllabus payloads
│   ├── models/               # Domain & analytics models (Project, Task, TimeLog, AppState)
│   ├── providers/            # Riverpod state notifiers and derived providers
│   ├── screens/              # Feature screens (home, curriculum, projects, tasks, timer, analytics, settings, onboarding, auth)
│   ├── services/             # SQLite, sync, backup, restore journal, notifications, audio, updates
│   ├── theme/                # Light/dark palettes, typography & task tokens
│   └── widgets/              # Reusable UI components across features
├── modulix_landing_page/     # Official web portal and GDPR account/data deletion hub
├── supabase/migrations/      # Append-only cloud schema & RLS migrations
├── test/                     # Automated unit, integration & widget regression tests (617+ cases)
├── tool/release.sh           # End-to-end version sync, APK sign, GH release & portal deploy
├── CHANGELOG.md
├── CONTRIBUTING.md
└── pubspec.yaml
```

---

## Android Distribution (`v1.41.0`)

| Property | Configuration |
| :--- | :--- |
| **Application ID** | `com.modulix.app` |
| **Latest Release** | `v1.41.0` (Build `146` / `CKPT-276`) |
| **Supported ABIs** | Universal (`arm64-v8a`, `armeabi-v7a`, `x86_64`) |
| **SDK Range** | Min Android 7.0 (`API 24`) · Target Android 16 (`API 36`) |
| **Signing & Shrinking** | APK Signature Scheme v2/v3 (RSA 2048 upload keystore) · R8 + desugaring |

Verify any downloaded release binary with `apksigner`:

```bash
apksigner verify --verbose --print-certs modulix-v1.41.0.apk
```

---

## Developer Quickstart

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`3.47.4+`, Dart `3.13+`)
- Android Studio / Android SDK (`API 36` build tools) & **Java 17**
- Node.js `20+` (only required for changes inside `modulix_landing_page/`)

### Local Setup & Verification

```bash
git clone https://github.com/RxREAPER/Modulix.git
cd Modulix

flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
```

### Automated Release Pipeline

Production releases synchronize versions across Flutter (`pubspec.yaml`, `lib/config/app_metadata.dart`) and the web portal (`modulix_landing_page/src/lib/constants.ts`), compile and verify the signed universal APK, publish to GitHub Releases, and deploy Cloudflare Pages:

```bash
./tool/release.sh <version> "<summary>" [--dry-run] [--skip-tests]
```

> **Note:** Local builds tuned for 4 GB RAM hosts use `org.gradle.jvmargs=-Xmx1024m` in [android/gradle.properties](android/gradle.properties); `tool/release.sh` sets `GRADLE_OPTS=-XX:MaxMetaspaceSize=512m` for release R8 compilation.

---

## Documentation Index

| Document | Purpose |
| :--- | :--- |
| [AGENTS.md](AGENTS.md) | Scope-based testing workflow, Flutter standards & release invariants |
| [docs/ECOSYSTEM.md](docs/ECOSYSTEM.md) | System topology, SQLite & sync rules, security & keystore policies |
| [docs/WORKING_CONTEXT.md](docs/WORKING_CONTEXT.md) | Current architecture, route map, persistence stores & active context |
| [docs/features/README.md](docs/features/README.md) | Authoritative per-feature contract index (`app-shell`, `tasks-and-projects`, `focus-current`, `progress-current`, `library-current`, `account-and-sync`, `data-safety`) |
| [docs/FEATURE_VERIFICATION.md](docs/FEATURE_VERIFICATION.md) | Evidence ledger for automated suites and physical device checks |
| [docs/BUILD_CHECKPOINTS.md](docs/BUILD_CHECKPOINTS.md) | Chronological checkpoints and build manifests |
| [CHANGELOG.md](CHANGELOG.md) | Semantic release history |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Development setup, code principles & PR checklist |

---

## License & Disclaimer

Licensed under the [MIT License](LICENSE).

*Medical Disclaimer: Modulix is an educational study companion built for medical exam preparation. It does not provide medical advice, diagnosis, or clinical treatment recommendations.*
