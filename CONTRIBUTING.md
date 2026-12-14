# Contributing to Modulix

First off, thank you for considering contributing to Modulix! Medical education software demands the highest level of craftsmanship, zero latency, reliable offline state persistence, and clinical precision.

---

## 🏛 Code Architecture Principles

1. **State Isolation & Performance:**
   - Use scoped Riverpod providers and avoid full-tree widget rebuilds.
   - Preserve existing theme tokens, typography, and `RepaintBoundary` isolation in scrolling timelines.
   - Follow Flutter `3.41+` standards in [AGENTS.md](AGENTS.md) (`ScrollCacheExtent`, `onReorderItem`, `Alignment.topCenter` on `SizeTransition`, and defensive model deserialization).
2. **Tactile Feedback & Accessibility:**
   - Provide clean press feedback and light haptics where interactive controls trigger actions.
   - Verify text scaling (`2×`) and both light/dark themes on modified screens.
3. **Domain & Persistence Invariants:**
   - Use `MetricsService` / the configured `dayStartHour` (default 5:00 AM) — never calendar midnight — for study days, streaks, and rollover logic.
   - Maintain explicit attribution on `TimeLog` records and add incremental SQLite migrations (never drop production columns).
   - Preserve single-active-device cloud sync locks, outbox retries/DLQ handling, and offline-first local writes.

---

## 🛠 Local Development Setup

### Prerequisites
- Flutter SDK (`3.47.4+`) & Dart SDK (`3.13+`)
- Android Studio / Android SDK (`API 36`) & Java 17
- Node.js `20+` (if editing `modulix_landing_page/`)

### Getting Started
```bash
# 1. Clone repository
git clone https://github.com/RxREAPER/Modulix.git
cd Modulix

# 2. Install dependencies
flutter pub get

# 3. Run static analysis
flutter analyze --no-fatal-infos

# 4. Run test suite
flutter test

# 5. Launch debug app
flutter run
```

---

## 🧪 Testing & Quality Assurance

Before submitting any Pull Request:
1. Run `flutter analyze --no-fatal-infos` — zero errors or warnings.
2. Run `flutter test` — ensure unit, integration, and widget tests pass.
3. Record verification evidence accurately in `docs/FEATURE_VERIFICATION.md` and update `docs/AGENT_HANDOFF.md`.
4. Register a checkpoint entry in `docs/BUILD_CHECKPOINTS.md` (`CKPT-XXX`) with a matching conventional commit:
   ```bash
   git commit -m "checkpoint(<category>): <concise summary>"
   ```

---

## 📄 License
By contributing to Modulix, you agree that your contributions will be licensed under its [MIT License](LICENSE).
