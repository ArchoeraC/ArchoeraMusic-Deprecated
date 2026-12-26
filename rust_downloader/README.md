# Archoera Downloader - Rust Module

## Overview

High-performance asynchronous music downloader for Archoera Music Player.

### Features

- 🚀 Async/await based on Tokio
- 📡 HTTP/HTTPS download with progress tracking
- 🎵 Multiple quality support (Standard, High, Lossless, HiRes)
- ⚡ Concurrent downloads management
- 📊 Real-time progress reporting
- 🔄 Pause/Resume support (planned)
- 🛡️ Error handling and recovery

## Architecture

```
src/
├── lib.rs           # Library entry point
├── downloader.rs    # Core download logic
├── manager.rs       # Download task management
├── models.rs        # Data structures
└── error.rs         # Error types
```

## Usage

### As a Library

```rust
use arch_downloader::*;
use std::path::PathBuf;

#[tokio::main]
async fn main() -> Result<()> {
    // Initialize
    init()?;
    
    // Create manager
    let manager = create_manager(PathBuf::from("./downloads"));
    
    // Add download task
    manager.add_task(
        "song_123".to_string(),
        "https://example.com/song.mp3".to_string(),
        DownloadInfo {
            id: "song_123".to_string(),
            title: "Song Title".to_string(),
            artist: "Artist".to_string(),
            album: Some("Album".to_string()),
            duration: Some(240),
            cover_url: None,
            quality: Quality::High,
            file_size: None,
        },
        Quality::High,
    ).await?;
    
    // Start download
    manager.start_task("song_123".to_string()).await?;
    
    // Monitor progress
    while let Ok(progress) = manager.get_progress().await {
        for p in progress {
            println!("{}: {:.2}%", p.id, p.percentage());
            if p.is_complete() {
                break;
            }
        }
    }
    
    Ok(())
}
```

### Integration with Flutter

Using `flutter_rust_bridge`:

```dart
// Enable flutter feature
// cargo build --features flutter
```

### Integration with Android

Using JNI:

```rust
// Enable android feature
// cargo build --features android
```

## Building

```bash
# Debug build
cargo build

# Release build
cargo build --release

# With Flutter support
cargo build --features flutter

# With Android support
cargo build --features android
```

## Configuration

Environment variables:
- `RUST_LOG`: Log level (debug, info, warn, error)
- `ARCH_DOWNLOAD_DIR`: Default download directory

## License

AGPL-3.0
