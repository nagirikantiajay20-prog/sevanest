# SevaNest Customer App

Flutter app for customers to find, interview, book and pay verified household workers
(Riverpod, go_router, dio). Android and iOS, three flavors: `dev`, `stg`, `prod`.

## Quick start

```bash
flutter pub get
flutter run --flavor dev -t lib/main_dev.dart      # starts on mock data; the dev menu switches Live / Mock
flutter analyze
flutter test
flutter build apk --debug --flavor dev -t lib/main_dev.dart
```

Entry points: `lib/main_dev.dart`, `lib/main_stg.dart`, `lib/main_prod.dart`.
Firebase client files (`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`) and the
release keystore (`android/key.properties`) are described in [docs/HANDOFF.md](docs/HANDOFF.md).

## Layout

| Path | What is in it |
| --- | --- |
| `lib/` | App code: `app/` (router, theme), `core/` (network, storage, shared widgets), `features/<name>/`, `l10n/` |
| `test/`, `integration_test/` | Unit, widget and flow tests |
| `assets/` | Fonts, branding, images |
| `android/`, `ios/` | Platform projects |
| `design/` | Design tokens and reference screens |
| `docs/` | All documentation, see [docs/README.md](docs/README.md) |
| `tool/` | Developer scripts |
| `.github/workflows/ci.yml` | CI: analyze, test, debug APK build |

Project guidance for contributors and coding agents: [AGENTS.md](AGENTS.md).
Product and design context: [PRODUCT.md](PRODUCT.md), [DESIGN.md](DESIGN.md).
