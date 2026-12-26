# Archoera Music Player

A modern cross-platform music player with Flutter frontend and hybrid backend architecture.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Flutter Frontend                         │
│  (UI, State Management, User Interaction)                   │
└──────────────┬──────────────────────────────────────────────┘
               │
               │  FFI / HTTP / WebSocket
               │
    ┌──────────┼──────────┬─────────────────────────┐
    │          │          │                         │
    ▼          ▼          ▼                         ▼
┌────────┐ ┌────────┐ ┌──────────┐        ┌─────────────┐
│  C++   │ │  C#    │ │   Rust   │        │   Node.js   │
│ Core   │ │ Module │ │ Downloader│        │  API Service│
│        │ │        │ │          │        │             │
│ - Audio│ │ - Windows│ │ - HTTP  │        │ - NetEase   │
│ - Media│ │   Integration│ │ - Async │        │ - QQ Music  │
│ - Library│ │        │ │ - Queue │        │ - Search    │
└────────┘ └────────┘ └──────────┘        └─────────────┘
```

## Project Structure

```
ArchoeraMusic/
├── flutter_frontend/     # Flutter UI application
├── core_cpp/            # C++ audio engine core
├── rust_downloader/     # Rust download manager
├── nodejs_api/          # Node.js third-party API service
└── docs/                # Documentation
```

## Features

### Core Features
- 🎵 High-quality audio playback
- 📚 Local music library management
- 🔍 Search across multiple platforms
- ⬇️ Multi-threaded downloading
- 🎨 Beautiful Material Design UI
- 🌙 Dark/Light theme support
- 📱 Cross-platform (Windows, macOS, Linux, Android, iOS)

### Backend Modules

#### C++ Core (`core_cpp/`)
- Audio decoding using FFmpeg
- Audio playback and processing
- Media file scanning
- Library management with SQLite
- FFI interface for Flutter

#### Rust Downloader (`rust_downloader/`)
- High-performance async downloads
- Progress tracking
- Queue management
- Error handling and recovery
- FFI interface for Flutter

#### Node.js API (`nodejs_api/`)
- NetEase Cloud Music integration
- QQ Music integration
- RESTful API
- Response caching
- Rate limiting

## Tech Stack

### Frontend
- **Flutter** - Cross-platform UI framework
- **flutter_bloc** - State management
- **just_audio** - Audio playback
- **dio** - HTTP client
- **hive** - Local storage

### Backend
- **C++17** - Audio engine core
- **Rust** - Download manager
- **Node.js/TypeScript** - API service
- **FFmpeg** - Audio decoding
- **SQLite** - Library database

## Getting Started

### Prerequisites

- Flutter SDK (>= 3.0)
- C++17 compiler (MSVC, GCC, or Clang)
- Rust (>= 1.70)
- Node.js (>= 18)
- FFmpeg development libraries

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/Archoera/ArchoeraMusic.git
cd ArchoeraMusic
```

2. **Install Flutter dependencies**
```bash
cd flutter_frontend
flutter pub get
```

3. **Build C++ core**
```bash
cd core_cpp
mkdir build && cd build
cmake ..
cmake --build . --config Release
```

4. **Build Rust downloader**
```bash
cd rust_downloader
cargo build --release
```

5. **Install Node.js dependencies**
```bash
cd nodejs_api
pnpm install
```

### Running the Application

1. **Start the API service**
```bash
cd nodejs_api
pnpm dev
```

2. **Run the Flutter app**
```bash
cd flutter_frontend
flutter run
```

## Configuration

### Environment Variables

```bash
# Node.js API Service
PORT=3000
LOG_LEVEL=info
CACHE_TTL=300

# Flutter App
API_BASE_URL=http://localhost:3000
```

## Development

### Code Style

- **Flutter**: Follow Dart style guide
- **C++**: Follow C++ Core Guidelines
- **Rust**: Follow Rust API Guidelines
- **Node.js**: Follow TypeScript ESLint config

### Testing

```bash
# Flutter tests
cd flutter_frontend
flutter test

# Rust tests
cd rust_downloader
cargo test

# Node.js tests
cd nodejs_api
pnpm test
```

## Contributing

We welcome contributions! Please see our [Contributing Guide](docs/CONTRIBUTING.md) for details.

## License

AGPL-3.0 License - see [LICENSE](LICENSE) for details.

## Acknowledgments

- [Flutter](https://flutter.dev)
- [FFmpeg](https://ffmpeg.org)
- [NetEase Cloud Music API](https://github.com/Binaryify/NeteaseCloudMusicApi)
- [SPlayer-Next](https://github.com/SPlayer-Dev/SPlayer-Next)

## Contact

- Website: [Archoera Music](https://archoera.github.io)
- Email: contact@archoera.com
- Discord: [Join our server](https://discord.gg/archoera)
