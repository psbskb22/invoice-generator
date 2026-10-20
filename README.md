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
  - Dependency injection using GetIt
  - BLoC pattern for state management

- **Modern UI**
  - Material Design 3
  - Custom color scheme (Primary: #DDA109, Secondary: #E1B64A)
  - Responsive layouts

### 🚧 In Progress
- Company configuration (name, logo, GST number)
- Invoice management (create, edit, list, view)
- Local storage with Isar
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
│   │   └── presentation/  # UI (BLoC, pages, widgets)
│   ├── company_config/    # Company configuration (coming soon)
│   └── invoice/           # Invoice management (coming soon)
└── pages/                 # Shared pages
```

## Tech Stack

- **Framework**: Flutter 3.10+
- **State Management**: flutter_bloc
- **Backend**: Firebase (Auth, Firestore, Storage)
- **Local Database**: Isar
- **Dependency Injection**: GetIt
- **Functional Programming**: Dartz
- **PDF Generation**: syncfusion_flutter_pdf
- **Excel Generation**: syncfusion_flutter_xlsio

## Getting Started

### Prerequisites
- Flutter SDK 3.10 or higher
- Dart SDK 3.10 or higher
- Firebase project (see [FIREBASE_SETUP.md](FIREBASE_SETUP.md))

### Installation

1. **Clone the repository**
   ```bash
   git clone <your-repo-url>
   cd invoice_generator
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Set up Firebase**
   Follow the instructions in [FIREBASE_SETUP.md](FIREBASE_SETUP.md)

4. **Run the app**
   ```bash
   flutter run
   ```

## Development

### Running Tests
```bash
flutter test
```

### Code Generation
For Isar database schema generation:
```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

### Format Code
```bash
flutter format .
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
- [ ] Offline mode with Isar
- [ ] Invoice templates
- [ ] Payment tracking
- [ ] Analytics dashboard

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

This project is private and proprietary.

## Contact

For questions or support, please contact the development team.
