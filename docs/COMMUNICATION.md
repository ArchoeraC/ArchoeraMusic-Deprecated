# Archoera Music Player - Communication Architecture

## Overview

This document describes how different modules communicate with each other in the Archoera Music Player.

## Communication Methods

### 1. Flutter ↔ C++ Core (FFI)

**Method**: Direct FFI (Foreign Function Interface)

```dart
// Flutter side
class ArchoeraCore {
  final DynamicLibrary _lib = Platform.isWindows
      ? DynamicLibrary.open('archoera_core.dll')
      : DynamicLibrary.open('libarchoera_core.so');

  final AudioInit = NativeCallable<
          Int32 Function()>(
      (Pointer<Void> context) => 0,
      exceptionalReturn: 0,
  );

  int audioInit() {
    final func = _lib.lookupFunction<Int32 Function(), int Function()>(
      'arch_audio_init',
    );
    return func();
  }
}
```

```cpp
// C++ side
ARCH_API int arch_audio_init() {
    return AudioEngine::getInstance().initialize() ? 0 : -1;
}
```

**Use Cases**:
- Audio playback control
- Media library management
- Audio processing

### 2. Flutter ↔ Rust Downloader (FFI)

**Method**: FFI with async callbacks

```dart
// Flutter side
class DownloadManager {
  final DynamicLibrary _lib = Platform.isWindows
      ? DynamicLibrary.open('arch_downloader.dll')
      : DynamicLibrary.open('libarch_downloader.so');

  void startDownload(String id, String url) {
    final func = _lib.lookupFunction<
        Void Function(Pointer<Utf8>, Pointer<Utf8>),
        void Function(Pointer<Utf8>, Pointer<Utf8>)>(
      'arch_download_start',
    );
    func(id.toNativeUtf8(), url.toNativeUtf8());
  }
}
```

```rust
// Rust side
#[no_mangle]
pub extern "C" fn arch_download_start(id: *const c_char, url: *const c_char) {
    let id = unsafe { CStr::from_ptr(id) }.to_string_lossy().into_owned();
    let url = unsafe { CStr::from_ptr(url) }.to_string_lossy().into_owned();
    
    tokio::spawn(async move {
        // Download logic
    });
}
```

**Use Cases**:
- Music file downloads
- Download queue management
- Progress tracking

### 3. Flutter ↔ Node.js API (HTTP/REST)

**Method**: RESTful HTTP API

```dart
// Flutter side
class ApiService {
  final Dio _dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api'));

  Future<SearchResults> search(String query) async {
    final response = await _dio.get('/netease/search', queryParameters: {
      'query': query,
      'type': 'song',
      'limit': 20,
    });
    return SearchResults.fromJson(response.data['data']);
  }

  Future<String> getSongUrl(String id) async {
    final response = await _dio.get('/netease/song/$id/url');
    return response.data['data']['url'];
  }
}
```

```typescript
// Node.js side
@Get('/netease/search')
async search(@Query('query') query: string) {
  const results = await neteaseService.search(query);
  return { code: 200, data: results };
}
```

**Use Cases**:
- Search across platforms
- Get song/album/artist details
- Get playback URLs
- Get playlist information

### 4. Flutter ↔ Node.js API (WebSocket)

**Method**: WebSocket for real-time updates

```dart
// Flutter side
class StreamingService {
  late WebSocketChannel _channel;

  void connect() {
    _channel = WebSocketChannel.connect(
      Uri.parse('ws://localhost:3000/ws'),
    );
    
    _channel.stream.listen((message) {
      // Handle real-time updates
    });
  }

  void sendLyricRequest(String songId) {
    _channel.sink.add(jsonEncode({
      'type': 'lyric',
      'songId': songId,
    }));
  }
}
```

```typescript
// Node.js side
wss.on('connection', (ws) => {
  ws.on('message', (message) => {
    const data = JSON.parse(message);
    if (data.type === 'lyric') {
      // Send lyric updates
    }
  });
});
```

**Use Cases**:
- Real-time lyric synchronization
- Live status updates
- Push notifications

## Data Flow

### Music Playback Flow

```
User taps play
    ↓
Flutter UI
    ↓
C++ Audio Engine (via FFI)
    ↓
Load audio file
    ↓
Decode with FFmpeg
    ↓
Play through platform audio API
    ↓
Update UI with progress
```

### Music Search Flow

```
User searches
    ↓
Flutter UI
    ↓
Node.js API (HTTP)
    ↓
NetEase/QQ Music API
    ↓
Parse and cache results
    ↓
Return to Flutter
    ↓
Display results
```

### Music Download Flow

```
User downloads
    ↓
Flutter UI
    ↓
Rust Downloader (via FFI)
    ↓
HTTP download with progress
    ↓
Save to disk
    ↓
Add to library (C++)
    ↓
Update UI
```

## Error Handling

### FFI Errors

```dart
try {
  final result = _core.audioPlay();
  if (result != 0) {
    throw AudioException('Failed to play audio: $result');
  }
} catch (e) {
  logger.e('Audio playback error', error: e);
  showErrorMessage('Playback failed');
}
```

### HTTP Errors

```dart
try {
  final response = await _dio.get('/api/netease/song/$id');
  if (response.data['code'] != 200) {
    throw ApiException(response.data['message']);
  }
} on DioException catch (e) {
  logger.e('API error', error: e);
  if (e.response?.statusCode == 404) {
    showErrorMessage('Song not found');
  } else if (e.type == DioExceptionType.connectionTimeout) {
    showErrorMessage('Connection timeout');
  }
}
```

## Security Considerations

1. **API Keys**: Store in environment variables, never in code
2. **HTTPS**: Always use HTTPS for API communication
3. **Input Validation**: Validate all user inputs
4. **Rate Limiting**: Implement rate limiting for API calls
5. **CORS**: Properly configure CORS for web access

## Performance Optimization

1. **Caching**: Cache API responses with TTL
2. **Connection Pooling**: Reuse HTTP connections
3. **Async Operations**: Use async/await for all I/O
4. **Batch Operations**: Batch database queries
5. **Lazy Loading**: Load data on demand

## Testing

### Integration Tests

```dart
test('should play audio via FFI', () async {
  final core = ArchoeraCore();
  expect(core.audioInit(), 0);
  expect(core.audioLoad('test.mp3'), 0);
  expect(core.audioPlay(), 0);
});

test('should search via API', () async {
  final api = ApiService();
  final results = await api.search('test');
  expect(results.songs, isNotEmpty);
});
```
