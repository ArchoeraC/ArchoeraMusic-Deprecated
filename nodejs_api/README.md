# Archoera API Service - Node.js Module

## Overview

Third-party music API integration service for Archoera Music Player.

### Supported Platforms

- 🎵 **NetEase Cloud Music** (网易云音乐)
- 🎵 **QQ Music** (QQ 音乐)
- 🔜 More platforms coming soon

### Features

- 🔍 Search songs, albums, artists, playlists
- 🎵 Get song playback URLs
- 📀 Get album/artist/playlist details
- 💬 Get comments (NetEase)
- 🚀 High-performance async/await
- 📝 Comprehensive logging
- 🔒 CORS enabled

## API Endpoints

### Health Check

```bash
GET /api/health
GET /api/health/ready
GET /api/health/live
```

### NetEase Cloud Music

```bash
# Search
GET /api/netease/search?query=周杰伦&type=song&limit=20&offset=0

# Get song detail
GET /api/netease/song/:id

# Get song URL
GET /api/netease/song/:id/url?quality=high

# Get album detail
GET /api/netease/album/:id

# Get artist detail
GET /api/netease/artist/:id?limit=50&offset=0

# Get playlist detail
GET /api/netease/playlist/:id

# Get playlist comments
GET /api/netease/playlist/:id/comments?limit=20&offset=0
```

### QQ Music

```bash
# Search
GET /api/qq/search?query=周杰伦&type=song&limit=20&offset=0

# Get song detail
GET /api/qq/song/:id

# Get song URL
GET /api/qq/song/:id/url?quality=high
```

## Quality Options

- `standard` - 128kbps
- `high` - 320kbps
- `lossless` - Lossless
- `hires` - Hi-Res

## Installation

```bash
pnpm install
```

## Development

```bash
# Development mode with hot reload
pnpm dev

# Build for production
pnpm build

# Run production build
pnpm start

# Lint
pnpm lint
```

## Configuration

Environment variables:

- `PORT` - Server port (default: 3000)
- `NETEASE_API_URL` - NetEase API base URL
- `QQ_API_URL` - QQ Music API base URL
- `CACHE_TTL` - Cache time-to-live in seconds
- `LOG_LEVEL` - Log level (debug, info, warn, error)

## Usage Example

```typescript
import fetch from 'node-fetch';

// Search for songs
const response = await fetch('http://localhost:3000/api/netease/search?query=周杰伦&type=song');
const data = await response.json();
console.log(data.data.songs);

// Get song URL
const urlResponse = await fetch('http://localhost:3000/api/netease/song/123456/url?quality=high');
const urlData = await urlResponse.json();
console.log(urlData.data.url);
```

## Integration with Flutter

The Flutter frontend can communicate with this service using HTTP:

```dart
final response = await dio.get(
  'http://localhost:3000/api/netease/search',
  queryParameters: {'query': '周杰伦', 'type': 'song'},
);
```

## License

AGPL-3.0
