# Invoice Generator

A professional Flutter application for generating and managing invoices with Firebase integration and local storage.

## Features

### ✅ Implemented
- **Authentication**
  - Email/Password authentication
  - Google Sign-In
  - User session management
  
- **Clean Architecture**
  - Separation of concerns (Domain, Data, Presentation layers)
  - Dependency injection using just_di
  - Signal-based state management with just_signals

- **Modern UI**
  - Material Design 3
  - Custom color scheme (Primary: #DDA109, Secondary: #E1B64A)
  - Responsive layouts

### 🚧 In Progress
- Company configuration (name, logo, GST number)
- Invoice management (create, edit, list, view)
- Local storage with just_database
- PDF and Excel export functionality
- Comprehensive test coverage

## Architecture

This project follows **Clean Architecture** principles with three main layers:

```
lib/
├── core/                    # Core utilities and constants
│   ├── constants/          # App-wide constants
│   ├── di/                 # Dependency injection
│   ├── error/              # Error handling
│   ├── network/            # Network utilities
│   └── usecases/           # Base use case classes
├── features/               # Feature modules
│   ├── auth/              # Authentication feature
│   │   ├── data/          # Data sources and models
│   │   ├── domain/        # Entities, repositories, use cases
│   │   └── presentation/  # UI (controllers, pages, widgets)
│   ├── company_config/    # Company configuration (coming soon)
│   └── invoice/           # Invoice management (coming soon)
└── pages/                 # Shared pages
```

## Tech Stack

- **Framework**: Flutter 3.47.6 (pinned with FVM)
- **State Management**: just_signals
- **Backend**: Firebase (Auth, Firestore, Storage) via just_firebase
- **Local Database**: just_database
- **Secure Storage**: just_storage
- **Dependency Injection**: just_di
- **Functional Programming**: Dartz
- **PDF Generation**: syncfusion_flutter_pdf
- **Excel Generation**: syncfusion_flutter_xlsio

## Getting Started

### Prerequisites
- Flutter SDK 3.47.6 (`fvm install` picks it up from `.fvmrc`)
- Dart SDK 3.13 or higher
- Firebase project (see [FIREBASE_SETUP.md](FIREBASE_SETUP.md))

### Installation

1. **Clone the repository**
   ```bash
   git clone <your-repo-url>
   cd invoice_generator
   ```

2. **Fetch just_firebase**
   The app depends on a local checkout of
   [just_firebase](https://github.com/just-unknown-dev/just-firebase) in
   `packages/` (gitignored):
   ```bash
   git clone -b release/0.2.0 https://github.com/just-unknown-dev/just-firebase.git packages/just_firebase
   ```

3. **Install dependencies**
   ```bash
   flutter pub get
   ```

4. **Set up Firebase**
   The Firebase config files are gitignored. Generate them with
   `flutterfire configure` as described in [FIREBASE_SETUP.md](FIREBASE_SETUP.md).

5. **Run the app** on Android, web (`-d chrome`), Windows (`-d windows`),
   macOS (`-d macos`) or iOS:
   ```bash
   flutter run
   ```

## Development

### Running Tests
```bash
flutter test
```

### Format Code
```bash
dart format .
```

## Project Status

This is an active development project. The following features are planned:

- [ ] Company profile management
- [ ] Invoice creation and editing
- [ ] Customer management
- [ ] Product/Service catalog
- [ ] Tax calculations
- [ ] PDF invoice export
- [ ] Excel report export
- [ ] Cloud sync with Firestore
- [ ] Offline mode with just_database
- [ ] Invoice templates
- [ ] Payment tracking
- [ ] Analytics dashboard

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is private and proprietary.

## Contact

For questions or support, please contact the development team.
