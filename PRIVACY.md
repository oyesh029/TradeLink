# TradeLink Privacy Policy

_Last updated: 19 December 2026_

TradeLink is a business tool for import / export commission agents, importers and
exporters. This policy explains what the app stores and why.

## What we collect

* **Account details** you enter: name, e-mail address, phone number, company name and role.
* **Trade records** you create: clients, suppliers, RFQs, quotations, negotiation messages,
  orders, shipments, documents, invoices, ledger entries, disputes, compliance screenings,
  letters of credit, inspections and tasks.
* **Files** you choose to upload as trade documents (PDF, images, Word, Excel).
* An **activity log** of changes you make (what changed and when), kept as an audit trail.

We do not collect location, contacts, advertising identifiers or analytics trackers.

## Where it is stored

| Data | Service |
|---|---|
| Sign-in | Google Firebase Authentication |
| Trade records | Google Cloud Firestore, under your user ID |
| Uploaded files, activity log | Supabase (Postgres + Storage) |
| Theme and offline cache | Your device |

All traffic is encrypted (HTTPS/TLS). Security rules on Firestore and row-level
security on Supabase restrict every record and file to the signed-in owner. Files are
opened through signed links that expire after 10 minutes.

## Biometrics

Fingerprint and face unlock are handled by your device's operating system. TradeLink
never receives or stores biometric data.

## Device permissions

| Permission | Why |
|---|---|
| Internet, network state | Sync your workspace and check that you are online |
| Biometrics | Optional fingerprint or face unlock |

Files are chosen with the system file picker, so TradeLink never reads your storage.

## How we use your data

Only to provide the service: syncing your workspace across your devices, generating
documents and reports, and keeping a history of changes. We do not sell data, show
ads or share data with third parties beyond the hosting providers listed above.

## Retention and deletion

Your data is kept while your account exists. In the app, **Settings → Cloud & data →
Delete account** permanently deletes your account, all cloud trade records, uploaded
files and the activity log. You can also clear your workspace without deleting the
account.

## Your rights

You can see and correct your details at any time in the app, and delete everything as
described above. For any other request about your data, use the contact below.

## Children

TradeLink is intended for business users aged 18 and over.

## Changes and contact

We will update this page when the app's data use changes. For questions, contact the
support address shown in the app's store listing.
