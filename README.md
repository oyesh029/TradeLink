# TradeLink

Import / export commission agent platform built with Flutter. One app covers the
whole deal cycle — clients and suppliers, RFQs, quotations, negotiation, orders,
inspections, disputes, shipments, customs, documents, invoices, payments, letters of
credit, FX rates, reports and tasks — for agents, importers and exporters.

## Architecture

| Layer | Technology | Responsibility |
|---|---|---|
| UI | Flutter 3 (Material 3, glass design system in `lib/widgets/glass/`) | 31 module screens, 5-tab shell |
| State | `TradeState` (`ChangeNotifier` + `InheritedNotifier`) | In-memory workspace, offline-first |
| Identity | Firebase Authentication | E-mail / password, password reset, biometric unlock |
| Live data | Cloud Firestore | Per-user workspace `users/{uid}/…`, real-time streams, offline cache |
| Files & SQL | Supabase (Postgres + Storage) | Trade document files, audit trail, FX rates, HS tariff catalogue |
| Local | SQLite (`sqflite`) | Theme, offline demo accounts, document cache |

Supabase trusts Firebase as a third-party auth provider, so one sign-in secures both
backends. Every change in the app is written locally first, then to Firestore and to
the Supabase audit trail (`lib/services/sync/`).

```
lib/
  config/        build-time configuration (dart-define)
  models/        domain models + Firestore codecs
  services/      Firebase auth, Firestore sync, Supabase backend, coordinator
  state/         TradeState
  screens/       access, core, deal_cycle, logistics, finance, insights, shell
  widgets/       glass design system, cloud widgets
firestore.rules  owner-only security rules for every collection
supabase/        SQL migration: tables, RLS policies, storage bucket, seed data
```

## Run

```powershell
flutter pub get
flutter run                                   # development build, offline demo accounts on
flutter run --dart-define-from-file=env/prod.json   # with Supabase enabled
```

## Test

```powershell
flutter analyze
flutter test
```

## Release

See [DEPLOYMENT.md](DEPLOYMENT.md) for Firebase / Supabase setup, signing and store upload,
and [PRIVACY.md](PRIVACY.md) for the privacy policy.
