# Invoice Generator

GST invoicing for Indian businesses on Android, iOS, web, Windows and macOS. It works offline and syncs through Firebase.

## Features

### ✅ Implemented
- **Every platform, every window size**
  - Android, iOS, web, Windows and macOS (Linux is planned)
  - Bottom bar on phones, a rail on tablets, a sidebar on desktop; lists
    and details side by side on wide screens
  - Light and dark themes that follow the system
  - Shortcuts: Ctrl+N new invoice, Ctrl+S save, Ctrl+Enter issue,
    Ctrl+P preview or print, Esc close
- **Offline first**
  - Each account's data lives in a local just_database and syncs with
    Firestore when online; the last edit wins
- **Sign-in**
  - Email and password everywhere; Google on Android, iOS, macOS, web and
    Windows (through the browser; see [FIREBASE_SETUP.md](FIREBASE_SETUP.md))
- **GST invoicing**
  - Business profile: GSTIN (checked, sets the state), registration type,
    PAN, address, bank and UPI details
  - Customers (B2B with GSTIN, or B2C) and an item catalog with HSN/SAC codes
  - Invoices from draft to issued, numbered `INV/2026-27/0001` per financial
    year; void, duplicate
  - CGST + SGST (or UTGST) within a state, IGST between states; the GST
    slabs in force since September 2025; tax-inclusive prices; reverse
    charge; bills of supply for composition and unregistered businesses;
    round-off; amounts in words with lakh and crore
- **PDF**
  - Classic, Modern and Compact templates with the fields a tax invoice
    must show, in the business's accent colour
  - A UPI QR code for the amount due, plus bank details
  - Live preview beside the editor on desktop
  - Print on every platform; share on phones, save on desktop, download on
    the web
- **Getting paid**
  - Record full or part payments (UPI, bank transfer, cash, card, cheque);
    each gets a receipt number, `RC/2026-27/0001`, and a receipt PDF
  - Invoices show unpaid, partly paid, paid or overdue, and filter by it;
    PDFs show what is paid and the balance, and paid invoices are stamped
    PAID
  - Reminders through your own WhatsApp or email, or copied to paste
    anywhere
- **Quotes, credit notes and recurring invoices**
  - Quotes (`QT/`) can be marked accepted or declined, show when they have
    expired, and turn into an invoice draft with the same lines
  - Credit notes (`CN/`) are raised against an issued invoice, name it on
    the PDF, cannot credit more than it has left, and reduce its balance
  - Any invoice can repeat weekly, monthly, quarterly or yearly, as drafts
    or issued automatically; invoices missed while the app was closed are
    made when it next opens, once per run even across devices

- **Dashboard and reports**
  - Sales this month and year, collections, what is outstanding and
    overdue, a monthly chart, top customers and the latest invoices
  - Sales summary, receivables ageing, and GSTR-1 (B2B, B2CL, B2CS, credit
    notes, HSN summary, documents issued) and GSTR-3B outward-supply
    figures for any month, quarter or year
  - Every report exports to Excel, and each table to CSV

### 🚧 Next
Linux, which needs a REST backend for Firebase; see
[docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md).

## Architecture

Clean Architecture layers (domain, data, presentation) per feature:

```
lib/
├── app/                    # Router, adaptive shell, theme, shared widgets
├── core/
│   ├── data/               # Local stores and syncable records
│   ├── database/           # just_database schema
│   ├── format/             # Money, dates, amounts in words
│   ├── gst/                # GST maths, rates, GSTIN, states, financial year
│   ├── payments/           # UPI links
│   ├── session/            # Per-user session: database, sync, services
│   └── sync/               # Sync engine and Firestore remote store
└── features/
    ├── auth/
    ├── business/           # Business setup and settings
    ├── customers/
    ├── items/
    └── documents/          # Invoices: data, domain, pdf, presentation
```

## Tech Stack

- **Framework**: Flutter 3.50.0 (pinned in `just.json`)
- **UI**: material_ui (Material widgets, no longer part of the framework)
- **State Management**: just_signals
- **Backend**: Firebase Auth and Cloud Firestore
- **Local Database**: just_database
- **Secure Storage**: just_storage
- **Dependency Injection**: just_di
- **Functional Programming**: Dartz
- **Routing**: go_router
- **Charts**: fl_chart
- **PDF**: pdf and printing, with Noto Sans bundled for ₹
- **Excel Generation**: syncfusion_flutter_xlsio

## Getting Started

### Prerequisites
- [just](https://pub.dev/packages/just_core_cli): `dart pub global activate just_core_cli`.
  `just flutter …` runs the Flutter the project pins in `just.json` (3.50.0,
  with Dart 3.14); `just sdk install` installs it if it is not on the machine,
  and `just doctor` checks the setup. VS Code asks `just sdk path` for it.
- Firebase project (see [FIREBASE_SETUP.md](FIREBASE_SETUP.md))

### Installation

1. **Clone the repository**
   ```bash
   git clone <your-repo-url>
   cd invoice_generator
   ```

2. **Install dependencies** (all from pub.dev)
   ```bash
   just flutter pub get
   ```

3. **Set up Firebase**
   The Firebase config files are gitignored. Generate them with
   `flutterfire configure` as described in [FIREBASE_SETUP.md](FIREBASE_SETUP.md).

4. **Run the app** on Android, web (`-d chrome`), Windows (`-d windows`),
   macOS (`-d macos`) or iOS:
   ```bash
   just flutter run
   ```

## Development

### Running Tests
```bash
just flutter test
```

### Format Code
```bash
just dart format .
```

## Project Status

Under active development; [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md)
has the plan and the phases.

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is private and proprietary.

## Contact

For questions or support, please contact the development team.
