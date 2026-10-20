# Invoice Generator - Development Guide

## Project Overview

A comprehensive Flutter application for generating and managing invoices with Firebase integration, local storage, and export capabilities.

## Architecture

This project follows **Clean Architecture** principles with clear separation of concerns:

```
lib/
├── core/                           # Core utilities
│   ├── constants/                 # App-wide constants
│   ├── di/                        # Dependency injection setup
│   ├── error/                     # Error handling (failures & exceptions)
│   ├── network/                   # Network connectivity checking
│   ├── services/                  # PDF and Excel export services
│   └── usecases/                  # Base use case pattern
├── features/                      # Feature modules
│   ├── auth/                      # Authentication
│   ├── company_config/            # Company configuration
│   └── invoice/                   # Invoice management
└── pages/                         # Shared pages

Each feature follows:
features/[feature_name]/
├── data/
│   ├── datasources/              # Remote & Local data sources
│   ├── models/                   # Data models (JSON & SQL)
│   └── repositories/             # Repository implementations
├── domain/
│   ├── entities/                 # Business entities
│   ├── repositories/             # Repository contracts
│   └── usecases/                 # Business logic
└── presentation/
    ├── controller/               # State management (just_signals)
    ├── pages/                    # UI screens
    └── widgets/                  # Reusable widgets
```

## Features Implemented

### ✅ Authentication (Complete)
- **Email/Password Authentication**
  - Sign up with email, password, and display name
  - Sign in with email and password
  - Password validation (min 6 characters)
  - Email format validation

- **Google Sign-In**
  - One-tap Google authentication
  - Automatic user profile creation in Firestore

- **Session Management**
  - Persistent user sessions
  - Auto-login on app start
  - Secure sign out
  - Local caching of user data

**Files:**
- Domain: `lib/features/auth/domain/`
- Data: `lib/features/auth/data/`
- Presentation: `lib/features/auth/presentation/`

### ✅ Company Configuration (Complete)
- **Company Profile Management**
  - Company name, GST number
  - Contact details (phone, email, website)
  - Complete address (address, city, state, pincode, country)
  - Bank details (bank name, account number, IFSC code)

- **Logo Management**
  - Upload company logo to Firebase Storage
  - Logo URL storage in Firestore
  - Cached logo display

- **Data Persistence**
  - Firebase Firestore for cloud storage
  - Encrypted local caching (just_storage)
  - just_database schema (ready for offline mode)

**Files:**
- Domain: `lib/features/company_config/domain/`
- Data: `lib/features/company_config/data/`
- Presentation: `lib/features/company_config/presentation/controller/`
- SQL Model: `lib/features/company_config/data/models/company_sql_model.dart`

### ✅ Invoice Management (Complete)
- **Invoice Creation & Management**
  - Auto-generated invoice numbers (INV-YYYY-XXXX format)
  - Invoice dates and due dates
  - Customer information (name, email, phone, address, GST)
  - Multiple line items per invoice
  - Item-level details:
    - Description
    - Quantity & Rate
    - Discount percentage
    - Tax percentage
    - Automatic amount calculations

- **Invoice Status Tracking**
  - Draft
  - Pending
  - Paid
  - Overdue
  - Cancelled

- **Calculations**
  - Automatic subtotal calculation
  - Item-level and invoice-level discounts
  - Tax calculations
  - Grand total computation

**Files:**
- Domain: `lib/features/invoice/domain/`
- Data: `lib/features/invoice/data/`
- SQL Model: `lib/features/invoice/data/models/invoice_sql_model.dart`

### ✅ PDF Export (Complete)
- **Professional PDF Generation**
  - Company branding with logo and details
  - Customer billing information
  - Itemized invoice table
  - Automatic calculations display
  - Notes and terms & conditions
  - Custom color scheme (#DDA109 primary)

- **PDF Operations**
  - Generate PDF files
  - Share PDF via system share sheet
  - Print PDF directly
  - Save to device storage

**File:** `lib/core/services/pdf_export_service.dart`

### ✅ Excel Export (Complete)
- **Invoice List Export**
  - Export multiple invoices to Excel
  - Summary view with key fields
  - Formatted headers with custom colors
  - Auto-fitted columns

- **Detailed Invoice Export**
  - Single invoice detailed export
  - Company and customer information
  - Itemized breakdown
  - Calculations and totals

**File:** `lib/core/services/excel_export_service.dart`

### ✅ Local Storage with just_database (Schema Ready)
- **just_database Schema** (`lib/core/database/database_helper.dart`)
  - Company configuration table
  - Invoice and invoice item tables (items are deleted with their invoice)
  - Sync status tracking
  - Indexed fields for fast queries

**Model Files:**
- `lib/features/company_config/data/models/company_sql_model.dart`
- `lib/features/invoice/data/models/invoice_sql_model.dart`

## State Management

Using **signal-based controllers** with `just_signals`:
- Each controller exposes a `Signal` of sealed state classes
- Methods for user actions (no event classes)
- Pages rebuild with `SignalBuilder` and listen to the signal for one-off effects (snackbars, navigation)
- Separation of business logic from UI

**Controllers Implemented:**
- AuthController: Authentication state (app-wide)
- CompanyController: Company configuration state
- (InvoiceController: Ready for implementation)

## Dependency Injection

Using **just_di** for dependency injection:
- Centralized in `lib/core/di/injection_container.dart`
- Singleton instances for repositories and data sources
- AuthController is a lazy singleton; other controllers are factories
- Easy testability with mock injection

## Testing

Test structure follows the same architecture:

```
test/
├── features/
│   ├── auth/
│   │   └── domain/
│   │       └── usecases/
│   │           └── sign_in_with_email_and_password_test.dart
│   └── company_config/
│       └── domain/
│           └── usecases/
│               └── get_company_test.dart
└── (more tests to be added)
```

**Testing Tools:**
- `flutter_test` for unit tests
- `mocktail` for mocking dependencies

**Run Tests:**
```bash
flutter test
```

## Firebase Setup

### Required Services:
1. **Firebase Authentication**
   - Email/Password provider
   - Google Sign-In provider

2. **Cloud Firestore**
   - Collections: `users`, `companies`, `invoices`
   - Indexes: userId, status, createdAt

3. **Firebase Storage**
   - Bucket for company logos
   - Bucket for invoice attachments

### Security Rules (Recommended):

**Firestore:**
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /companies/{companyId} {
      allow read, write: if request.auth != null && 
        request.auth.uid == resource.data.userId;
    }
    match /invoices/{invoiceId} {
      allow read, write: if request.auth != null && 
        request.auth.uid == resource.data.userId;
    }
  }
}
```

**Storage:**
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /company_logos/{userId}/{fileName} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

## Running the Application

### Prerequisites:
- Flutter SDK 3.47.6 (pinned in `.fvmrc`)
- Dart SDK 3.13+
- Firebase project configured
- Android/iOS development setup

### Steps:
1. **Fetch just_firebase:**
   The app depends on a local checkout of
   [just_firebase](https://github.com/just-unknown-dev/just-firebase) in
   `packages/` (gitignored):
   ```bash
   git clone -b release/0.2.0 https://github.com/just-unknown-dev/just-firebase.git packages/just_firebase
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase:**
   - Follow `FIREBASE_SETUP.md`
   - Add `google-services.json` (Android)
   - Add `GoogleService-Info.plist` (iOS)

4. **Run the app:**
   ```bash
   flutter run
   ```

## Next Steps for Development

### UI Implementation Needed:
1. **Company Configuration Pages**
   - Company setup form
   - Logo upload interface
   - Company profile view/edit

2. **Invoice Management Pages**
   - Invoice list view
   - Invoice creation form
   - Invoice detail view
   - Invoice editing

3. **Dashboard**
   - Overview statistics
   - Recent invoices
   - Quick actions

4. **Export Features UI**
   - Export buttons in invoice detail
   - Share/Print options
   - Export confirmation dialogs

### Additional Features to Consider:
- Customer management
- Product/Service catalog
- Payment tracking
- Invoice templates
- Multi-currency support
- Tax configuration
- Reports and analytics
- Notifications
- Backup and restore

## Code Style

- Follow official Dart style guide
- Use meaningful variable names
- Add comments for complex logic
- Keep functions small and focused
- Write tests for business logic

## Git Workflow

```bash
# Feature branch
git checkout -b feature/invoice-list-ui

# Commit with meaningful messages
git commit -m "feat: add invoice list page with filtering"

# Push and create PR
git push origin feature/invoice-list-ui
```

## Support

For questions or issues:
1. Check existing documentation
2. Review Firebase setup
3. Check dependency versions
4. Run `flutter doctor` for environment issues

## License

This project is private and proprietary.
