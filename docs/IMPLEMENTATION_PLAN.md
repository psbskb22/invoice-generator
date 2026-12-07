# Invoice Generator — multi-platform v1 plan

Status: **approved** (2026-10-20). Linux is deferred; everything else is in scope.

Progress: phases 0–8 are done (2026-10-21); Windows Google sign-in needs your Desktop OAuth client to try (FIREBASE_SETUP.md). Where the build differs from this plan, the plan has been updated and the change is marked *Changed*.

## 1. Decisions so far

| Topic | Decision |
|---|---|
| Platforms | Android, web, Windows, macOS, iOS. **Linux deferred** (keeps its runner; no Firebase until a later REST backend) |
| Sign-in | Email/password everywhere. Google on Android, iOS, macOS and web (existing flows), and on Windows through a new browser-based flow in just_firebase |
| Market | India GST first |
| v1 scope | Core invoicing + GST + PDF, getting paid (no backend), more documents |
| Backend | None beyond Firebase (no Cloud Functions, no payment gateway) |
| FlutterFire | Done for Android, iOS, macOS, web and Windows. The generated files are gitignored; each clone runs `flutterfire configure` |
| Existing Firestore data | None, so no migration |
| Numbering | `INV/2026-27/0001`, plus `QT/`, `CN/`, `RC/` series |
| Tax cases (v1) | Regular taxpayers, reverse charge, bill of supply; exports/SEZ and cess later |
| Businesses | One per account in v1; data model ready for several |
| Charts | fl_chart |
| Theme | Follows the system light/dark setting; indigo seed colour (see section 6) |
| Delivery | This plan → your review → phases, one commit per logical step |

## 2. Platform matrix

| | Android | iOS | macOS | Web | Windows | Linux |
|---|---|---|---|---|---|---|
| Firebase | SDK | SDK | SDK | SDK | SDK (C++ desktop SDK, **beta**) | **Deferred**: no SDK; needs a REST backend |
| Email/password | ✅ | ✅ | ✅ | ✅ | ✅ | deferred |
| Google sign-in | google_sign_in | google_sign_in | google_sign_in | Firebase popup | Browser + loopback OAuth (phase 8) | — |
| Local data | just_database (file) | file | file | OPFS / IndexedDB | file | file |
| Save / share PDF | Share sheet | Share sheet | Save dialog | Browser download | Save dialog | Save dialog |
| Print | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Built and tested by me | ✅ | ❌ needs a Mac | ❌ needs a Mac | ✅ | ✅ | ❌ this PC is Windows (compile checks only) |

Firebase describes its desktop (C++) SDK as beta and intended for development. Windows will work, but treat it as the least proven platform.

## 3. Architecture

Same layers as today: `domain` (entities, use cases), `data` (repositories, data sources), `presentation` (just_signals controllers, pages). Also:

- **Offline-first.** just_database on the device is the source of truth. Screens read and write the local database only, so they are instant and work offline on every platform.
- **Sync engine** (`lib/core/sync/`). Every syncable row carries `id` (UUID), `updatedAt`, `deletedAt` (tombstone) and a local `syncState`.
  - *Push:* rows marked pending go to Firestore with a server timestamp `syncedAt`.
  - *Pull:* fetch documents with `syncedAt` newer than the last one seen, per collection. Live listeners keep this current while online.
  - *Conflicts:* last write wins on `updatedAt`, per document.
  - Runs at sign-in, app start/resume, on connectivity regain, and after local writes (debounced).
- **Firestore layout** (replaces today's top-level `users`, `companies`, `invoices`):
  ```
  businesses/{businessId}            profile, settings, ownerUid
    customers/{id}
    items/{id}                       product/service catalog
    documents/{id}                   invoices, quotes, credit notes (type field)
    payments/{id}                    payments; each gets a receipt number
    recurring/{id}                   recurring invoice profiles
  ```
  Security rules (`firestore.rules`, `storage.rules`, added to the repo) only let the business owner read or write its tree. The layout is ready for team members later.
- **Files.** Logo, signature and attachments live in Storage under `businesses/{id}/…`, with bytes cached locally so PDFs render offline.
- **Invoice numbers.** GST requires numbers that are consecutive, unique per financial year and at most 16 characters.
  - *Changed:* the next number follows the highest one among the documents on the device, which sync keeps current from other devices. Issuing works the same online and offline, with no Firestore transaction or `counters` collection.
  - Two devices issuing offline at the same time can pick the same number. The invoices list flags any clash; void one and issue it again to renumber it.
  - Drafts get no number until issued.
- **Routing.** go_router, with a URL for every screen (for example `/invoices/<id>`), so web gets deep links and the back button works.
- **Exports** produce bytes in memory; a small platform layer saves or shares them (no `dart:io` in shared code, which also fixes today's web crash).

### Firebase and Just packages

- *Changed:* the app no longer uses just_firebase. It talks to `firebase_auth` and `cloud_firestore` directly: `FirestoreRemoteStore` writes server timestamps and reads `Timestamp` values as plain millis, and `GoogleAuth` signs in on every platform, including Windows through the system browser (loopback redirect + PKCE → Google ID token → Firebase credential, in `lib/core/auth/`).
- just_storage and just_database come from pub.dev (2.x), which include the fixes the app needed (shared storage instance, cascade, migrations on an open database).
- **Later (Linux):** a REST backend for Auth and Firestore.
- Use just_database migrations properly for schema versions.

## 4. Data model

- **Business:**
  - Legal and trade name, GSTIN (validated; its first two digits set the state), registration type (regular, composition, unregistered), PAN.
  - Address, contact details.
  - Logo and signature.
  - Bank details (name, account, IFSC, branch) and UPI ID.
  - Defaults: due days, notes, terms, PDF template, accent colour.
- **Customer:** name, GSTIN (optional, so both B2B and B2C work), billing and shipping address with state, email, phone, notes.
- **Item:** name, description, goods or service, HSN/SAC, unit (GST UQC list), rate, GST rate, price includes tax yes/no.
- **Document** (invoice, quote, credit note):
  - Type, number, financial year, date, due date.
  - A **customer snapshot**, so old PDFs stay correct after a customer is edited.
  - Place of supply, reverse-charge flag.
  - Lines: description, HSN/SAC, quantity, unit, rate, discount, GST rate, taxable value, CGST/SGST/IGST.
  - Totals: taxable value, tax, round-off, grand total. *Changed:* paid and balance are worked out from the payments rather than stored, so payments recorded offline on two devices both count.
  - Status, notes, terms, template, and a link to a related document (quote → invoice, credit note → invoice).
- **Payment:** invoice, date, amount, method (UPI, bank transfer, cash, card, cheque), reference, receipt number.
- **Recurring profile:** template document, frequency (weekly, monthly, quarterly, yearly), start, end or count, next run date.

These replace today's `InvoiceEntity` and `CompanyEntity`. No screen uses them yet, and see open question 2 about existing Firestore data.

## 5. GST rules built in

- **Tax split:** CGST + SGST/UTGST when the supplier's state equals the place of supply, IGST otherwise. Place of supply defaults to the customer's state and stays editable.
- **Rates** come from an editable list. The defaults follow the slabs in force since September 2025: 0, 0.25, 3, 5, 18 and 40%.
- **Tax-invoice fields** (CGST Rule 46): supplier and recipient GSTIN and address, serial number, date, HSN/SAC, quantity and unit, taxable value, rate and amount of each tax, place of supply, reverse charge, signature.
- **Bill of supply** for composition or unregistered businesses (no tax shown).
- **Formatting:** round-off line; amount in words in the Indian system ("Rupees One Lakh Twenty Thousand Only"); ₹ with lakh/crore grouping.
- **Financial year** runs April–March and drives number series and reports.
- **Reports:** GSTR-1-style summary (B2B, B2C, credit notes, HSN summary) and GSTR-3B totals, exportable to Excel/CSV. Filing is not included.
- **Later:** e-invoicing (IRN + signed QR) and e-way bills.

## 6. Screens and adaptive layout

Layouts follow Material 3 window-size classes:

| Width | Navigation | Lists and details | Invoice editor |
|---|---|---|---|
| Compact (< 600) — phones | Bottom bar + "New" button | List → separate detail screen | Full screen; preview is a tab |
| Medium/expanded (600–1199) — tablets, small windows | Navigation rail | List and detail side by side from 840 | Preview opens as a side sheet |
| Large (≥ 1200) — desktop/landscape | Sidebar with labels | List and detail side by side, sortable table columns | **Form and live PDF preview side by side** |

**Desktop behaviour:**
- Shortcuts: Ctrl/Cmd+N new invoice, Ctrl+S save, Ctrl+P preview/print, Ctrl+F search, Esc close.
- Hover states, and right-click menus on list rows: open, duplicate, record payment, download PDF, delete.
- Window opens at 1280×800, minimum 900×600, set in each native runner (no extra package).
- Light and dark themes that follow the system setting, seeded from **indigo (#4F46E5)**. The old gold primary clashed with the amber used for "pending" and "overdue" states; indigo keeps paid (green), pending (amber) and overdue (red) easy to tell apart. Each business can still pick its own PDF accent colour.

**Screens:**
1. Sign in, sign up, reset password. On desktop: a brand panel beside the form.
2. Business setup wizard: GSTIN → state, address, logo, signature, UPI ID, bank details, numbering.
3. Dashboard: this month and this FY revenue, collected, outstanding, overdue, monthly chart, top customers, recent documents.
4. Invoices: list (search; filter by status, dates, customer), detail, editor.
5. Quotes: same screens; one tap converts to an invoice.
6. Credit notes: raised against an invoice; they reduce its balance.
7. Payments and receipts: record a payment from any invoice; receipt PDF.
8. Recurring invoices: profiles list and detail; due invoices are created when the app opens. *Changed:* a schedule is made from an existing invoice and copies its lines; changing the lines means repeating an updated invoice. A full template editor can follow.
9. Customers: list, detail with their documents and payments, editor.
10. Items catalog: list and editor.
11. Reports: sales summary, receivables ageing, GST summary, Excel/CSV export.
12. Settings: business, branding and templates (picker with preview), numbering, tax defaults, payment details, appearance, account.

## 7. PDF and sharing

- Two or three templates (Classic, Modern, Compact), all GST-compliant.
- Embedded Noto Sans font, so ₹ and Indian names render. The current built-in fonts have no ₹ glyph.
- Accent colour. *Changed:* logo and signature images wait until Firebase Storage is set up; v1 PDFs leave space to sign by hand.
- **UPI QR** on the invoice (`upi://pay?pa=…&pn=…&am=…&cu=INR&tn=<number>`) plus bank details.
- Print on every platform. Share sheet on mobile, save dialog on desktop, download on web.
- **Reminders without a backend:**
  - An overdue list with "Remind" actions that open WhatsApp (`wa.me`) or the email client with a prefilled message.
  - On mobile the PDF can be attached through the share sheet.

## 8. Phases

Each phase ends with analyze and tests passing, plus a Windows build and a web run checked in the browser.

| # | Phase | Done when |
|---|---|---|
| 0 | **Platform foundation:** Firebase options for Windows/macOS (after your `flutterfire configure`), byte-based export, logo upload with bytes, macOS entitlements, native window sizes, prune unused packages | App starts and signs in on Android, web and Windows; macOS/iOS compile config ready for your Mac |
| 1 | **Adaptive shell:** go_router, size classes, bottom bar / rail / sidebar, themes, shortcut framework, placeholder screens | Navigation works at all three widths and on web URLs |
| 2 | **Data foundation:** new entities, just_database schema with migrations, repositories, sync engine, Firestore/Storage rules, just_firebase timestamp support | Data created offline syncs to a second device; rules reject other users |
| 3 | **Core invoicing + GST:** setup wizard, customers, items, invoice editor with GST maths, numbering, statuses, list/detail | GST examples (intra-state, inter-state, inclusive pricing, round-off) match hand calculations in tests |
| 4 | **PDF:** templates, live preview pane, amount in words, UPI QR, print/share/save | Same invoice renders correctly on all platforms I can run |
| 5 | **Getting paid:** payments, receipts, partial payments, overdue, reminders | Balance and status update correctly; reminder links open |
| 6 | **More documents:** quotes → invoice, credit notes, recurring invoices | Conversion keeps the lines; credit notes adjust balances; recurring runs catch up after days offline |
| 7 | **Dashboard and reports:** KPIs, chart, ageing, GST summary, exports | Report totals reconcile with the documents in tests |
| 8 | **Windows Google sign-in** (in just_firebase) | Google sign-in works on a Windows build |
| — | **Linux** (deferred): REST backend for Auth and Firestore | — |

Phase 8 only touches just_firebase, so once phase 2 is done it could run in a parallel session alongside phases 3–7, if you want.

## 9. What you need to do

1. ~~Firebase config for Windows and macOS~~ — done. On a fresh clone, run `flutterfire configure --project=invoice-generator-334e5 --platforms=android,ios,macos,web,windows`; the generated files are gitignored.
2. **Firebase console → Authentication:** make sure Email/Password and Google are enabled.
3. **Android Google sign-in:** add your SHA-1/SHA-256 in the Firebase Android app settings and re-download `google-services.json`. It has no OAuth clients today.
4. **Windows Google sign-in (phase 8):** in Google Cloud Console for the same project, create an OAuth client of type *Desktop app*. Put its ID and secret in a gitignored config file I'll add. Google treats desktop client secrets as non-confidential; that's normal for installed apps.
5. **Deploy rules (phase 2):** `firebase deploy --only firestore:rules,storage`. I can run it with your OK, or you can.
6. **Web images:** set CORS on the Storage bucket (I'll add `cors.json`) with `gsutil cors set cors.json gs://invoice-generator-334e5.firebasestorage.app`.
7. **macOS and iOS:** build and test on a Mac; I can only keep them compiling.
8. ~~**Commit the just_storage/just_database fixes**, so the app can depend on them.~~ Done: both are published as 2.0.0 on pub.dev.

## 10. New dependencies

Only where no Just package fits:

- **go_router** (Flutter team): routing and web URLs.
- **url_launcher** (Flutter team): WhatsApp/email links, browser for desktop Google sign-in.
- **http** and **crypto** (Dart team): the desktop OAuth token exchange and PKCE.
- **fl_chart**: dashboard charts (or hand-drawn charts with no dependency — question 5).
- **Noto Sans font files** as assets.

Already present and reused: file_picker (save dialogs, image picking), printing, pdf (including QR codes), uuid, intl.

Likely removed as unused: flutter_svg, connectivity_plus, syncfusion_flutter_pdf (the `pdf` package covers PDFs).

## 11. Open questions

All resolved — see section 1.

## 12. Risks

- **Windows Firebase SDK is beta:** desktop auth or Firestore issues may need workarounds in the app.
- **Offline numbering:** two devices issuing invoices offline at the same time can clash; sync detects it and asks you.
- **just_database maturity:** the sessions found several bugs (lost writes, UNIQUE after ROLLBACK). v1 depends on those fixes and adds sync tests that exercise them.
- **No Mac here:** macOS/iOS issues will surface only when you build there.
