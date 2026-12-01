# Dijital Dünyam

Offline-first personal organizer (notes, lists, calendar, birthdays, routines,
tables). Flutter — MVP targets: **Android + Windows**.

- Project rules: [`CLAUDE.md`](CLAUDE.md)
- Product plan: [`docs/PLAN.md`](docs/PLAN.md)
- Current status: [`DURUM.md`](DURUM.md)

## Getting started

Requires Flutter 3.47.x (stable). Generated files (`*.g.dart`,
`*.freezed.dart`, localizations) are **not committed**; generate them after
cloning:

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows
```

## Checks

```bash
flutter analyze --fatal-infos
flutter test
```
