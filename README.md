# TradeLink

Import / export commission agent platform built with Flutter. One app covers the
whole deal cycle — clients and suppliers, RFQs, quotations, negotiation, orders,
inspections, disputes, shipments, customs, documents, invoices, payments, letters of
credit, FX rates, reports and tasks — for agents, importers and exporters.

## Contributors

| # | Name | Role | Details |
|---|---|---|---|
| 1 | **Awais** | Group Member | `@oyesh029` |
| 2 | **Furqan** | Group Member | — |
| 3 | **Umar** | Group Member | — |

See [CONTRIBUTORS.md](CONTRIBUTORS.md) for the collaboration workflow and contribution guide.

Highlights:

- **Works without a signal.** Every module saves on the device first. Clients, suppliers
  and tasks use Cloud Firestore when signed in and switch to the device automatically
  (with a "Saved on this device" notice and *Retry cloud*) when the cloud refuses or is
  unreachable.
- **Money flows are joined up.** Marking an invoice paid books the agent's commission
  in the earnings ledger, updates the dashboard and raises a payment alert.
- **Global search** (dashboard ⌕) across clients, orders, invoices, shipments,
  documents, suppliers, products, inquiries, letters of credit and modules.
- **CSV export** of clients, invoices and earnings for Excel / Google Sheets.

## Architecture (MVVM)

| Layer | Technology | Responsibility |
|---|---|---|
| Views (`lib/screens/`) | Flutter 3 (Material 3, glass design system in `lib/widgets/glass/`) | 37 lean screen files, 5-tab shell |
| ViewModels (`lib/viewmodels/`, `lib/core/mvvm/`) | `BaseViewModel` (`ChangeNotifier`) + `ListenableBuilder` | 10 feature ViewModels owning UI state, filters, validation, and async commands (zero direct service calls from screens) |
| Domain (`lib/domain/models/`) | Immutable domain models + codecs | Clean models shared across ViewModels and Views |
| Workspace State (`lib/state/`) | `TradeState` (`ChangeNotifier` + `InheritedNotifier`) | Shared offline-first workspace |
| Repositories (`lib/data/repositories/`) | `ClientRepository`, `UserCollectionRepository`, fallback wrappers | Single source of truth for cloud + device data |
| Services (`lib/data/services/`) | Firebase Auth, Firestore sync, Supabase, SQLite, Biometrics | Stateless wrappers around external SDKs |

Supabase trusts Firebase as a third-party auth provider, so one sign-in secures both
backends. Every change in the app is written locally first, then to Firestore and to
the Supabase audit trail (`lib/services/sync/`).

```
lib/
  core/mvvm/           BaseViewModel (busy, error, safe notify, runGuarded)
  domain/models/       Domain model layer barrel
  data/repositories/   Repository layer barrel (Firestore, local, fallback)
  data/services/       Service layer barrel (Firebase, Supabase, SQLite, biometrics)
  viewmodels/          All 10 feature ViewModels + barrel (Auth, AccountType, Registration, ClientList, ClientForm, Settings, Documents, CustomsHs, AiAssistant, StorageInspector)
  config/              build-time configuration (dart-define)
  models/              domain model implementations + Firestore codecs
  services/            backend implementations & sync layer
  state/               TradeState
  screens/             access, core, deal_cycle, logistics, finance, insights, shell
  widgets/             glass design system, cloud widgets
firestore.rules        owner-only security rules for every collection
supabase/              SQL migration: tables, RLS policies, storage bucket, seed data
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

`flutter test` skips the slow UI audit. To open every screen and tap every control
(and every control in the dialogs and pages they open) on two phone sizes and in dark
mode, run it on demand (about 10 minutes):

```powershell
flutter test --run-skipped -t audit test/module_audit_test.dart
```

## Release

See [DEPLOYMENT.md](DEPLOYMENT.md) for Firebase / Supabase setup, signing and store upload,
[SECURITY.md](SECURITY.md) for cybersecurity controls, [PRIVACY.md](PRIVACY.md) for the privacy policy,
and [CONTRIBUTORS.md](CONTRIBUTORS.md) for the project team (Awais, Furqan, Umar) and collaboration workflow.
