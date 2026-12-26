# Archoera Music Flutter Frontend

## Project Structure

```
lib/
├── main.dart              # Application entry point
├── app/                   # Application configuration
├── bloc/                  # BLoC state management
├── data/                  # Data layer
│   ├── models/           # Data models
│   ├── repositories/     # Data repositories
│   └── sources/          # Data sources (local/remote)
├── domain/               # Business logic layer
│   ├── entities/        # Business entities
│   ├── repositories/    # Repository interfaces
│   └── usecases/        # Business use cases
├── presentation/        # UI layer
│   ├── pages/          # App pages
│   ├── widgets/        # Reusable widgets
│   └── themes/         # Theme configurations
└── services/           # Application services
    ├── audio/         # Audio player service
    ├── api/           # API services
    └── native/        # Native bridge services
```

## Setup

1. Install dependencies:
```bash
flutter pub get
```

2. Run code generation:
```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

3. Run the app:
```bash
flutter run
```

## Architecture

This project follows Clean Architecture principles with three layers:

- **Presentation Layer**: Flutter widgets and BLoC state management
- **Domain Layer**: Business logic and entities
- **Data Layer**: Repository implementations and data sources

## Native Integration

The app communicates with native backends through:

- **C++ Core**: Audio playback and processing via FFI
- **Rust Module**: Download management via FFI
- **Node.js Service**: Third-party API integration via HTTP/WebSocket
