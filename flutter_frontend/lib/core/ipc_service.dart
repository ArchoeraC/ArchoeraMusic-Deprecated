import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';
import 'lyric_parser.dart';

class IpcService {
  static IpcService? _instance;
  HttpClient? _httpClient;
  String _baseUrl = 'http://127.0.0.1:10721';
  bool _isReady = false;
  Process? _apiProcess;

  IpcService._();

  static IpcService get instance => _instance ??= IpcService._();

  bool get isReady => _isReady;

  void setApiExePath(String path) {
    // Kept for compatibility but not used in HTTP mode
  }

  void setBaseUrl(String url) {
    _baseUrl = url;
  }

  /// Get the API directory relative to the executable.
  /// In release mode: <exe_dir>/api/
  /// In dev mode: <project_root>/nodejs_api/
  String _getApiDir() {
    final exePath = Platform.resolvedExecutable;
    final exeDir = File(exePath).parent.path;

    // Release mode: check bundled API directory
    final bundledApiDir = '$exeDir${Platform.pathSeparator}api';
    if (Directory(bundledApiDir).existsSync()) {
      debugPrint('[IPC] Release mode: API dir = $bundledApiDir');
      return bundledApiDir;
    }

    // Dev mode: look for nodejs_api in project structure
    // Try multiple possible locations
    final possibleDevDirs = [
      '${Directory.current.path}${Platform.pathSeparator}nodejs_api',
      '${exeDir}${Platform.pathSeparator}..${Platform.pathSeparator}nodejs_api',
      '${exeDir}${Platform.pathSeparator}..${Platform.pathSeparator}..${Platform.pathSeparator}nodejs_api',
    ];

    for (final devDir in possibleDevDirs) {
      final normalized = normalizePath(devDir);
      if (Directory(normalized).existsSync()) {
        debugPrint('[IPC] Dev mode: API dir = $normalized');
        return normalized;
      }
    }

    // Fallback: create a dummy path (will fail with clear error message)
    debugPrint('[IPC] Warning: API directory not found');
    return '${Directory.current.path}${Platform.pathSeparator}api';
  }

  /// Normalize path (remove .. and .)
  String normalizePath(String path) {
    final parts = path.split(Platform.pathSeparator);
    final result = <String>[];
    for (final part in parts) {
      if (part == '..') {
        if (result.isNotEmpty) result.removeLast();
      } else if (part != '.' && part.isNotEmpty) {
        result.add(part);
      }
    }
    return result.join(Platform.pathSeparator);
  }

  /// Find the Node.js executable, preferring bundled over system.
  String _findNodeExe(String apiDir) {
    // 1. Bundled node.exe (Windows) or node (Linux/macOS) in api dir
    if (Platform.isWindows) {
      final bundledNode = '$apiDir${Platform.pathSeparator}node.exe';
      if (File(bundledNode).existsSync()) {
        debugPrint('[IPC] Using bundled Node.js: $bundledNode');
        return bundledNode;
      }
    } else {
      final bundledNode = '$apiDir${Platform.pathSeparator}node';
      if (File(bundledNode).existsSync()) {
        debugPrint('[IPC] Using bundled Node.js: $bundledNode');
        return bundledNode;
      }
    }

    // 2. System node in PATH
    try {
      final result = Process.runSync(
        Platform.isWindows ? 'where' : 'which',
        ['node'],
      );
      if (result.exitCode == 0) {
        final nodePath = (result.stdout as String).trim().split('\n').first.trim();
        if (File(nodePath).existsSync()) {
          debugPrint('[IPC] Using system Node.js: $nodePath');
          return nodePath;
        }
      }
    } catch (_) {}

    throw Exception('Node.js not found. Please install Node.js 18+ or use the bundled package.');
  }

  Future<void> start() async {
    _httpClient = HttpClient();
    _httpClient!.connectionTimeout = const Duration(seconds: 10);

    // First try to connect to an already running server
    if (await _healthCheck()) {
      _isReady = true;
      debugPrint('[IPC] Connected to existing API server');
      return;
    }

    // Start API server process
    await _startApiProcess();
  }

  Future<void> _startApiProcess() async {
    final apiDir = _getApiDir();
    debugPrint('[IPC] API directory: $apiDir');

    // Check for self-contained API executable (Node.js SEA)
    final seaExe = Platform.isWindows
        ? '$apiDir${Platform.pathSeparator}archoera-api.exe'
        : '$apiDir${Platform.pathSeparator}archoera-api';

    if (File(seaExe).existsSync()) {
      debugPrint('[IPC] Starting self-contained API: $seaExe');
      await _launchProcess(seaExe, [], apiDir);
      return;
    }

    // Check for bundled API script (archoera-api.mjs)
    final mjsPath = '$apiDir${Platform.pathSeparator}archoera-api.mjs';
    final bundleMjsPath = '$apiDir${Platform.pathSeparator}bundle${Platform.pathSeparator}archoera-api.mjs';

    if (File(mjsPath).existsSync()) {
      debugPrint('[IPC] Found bundled API script: $mjsPath');
      final nodeExe = _findNodeExe(apiDir);
      await _launchProcess(nodeExe, ['--max-old-space-size=2048', mjsPath], apiDir);
      return;
    }

    if (File(bundleMjsPath).existsSync()) {
      debugPrint('[IPC] Found bundle API script: $bundleMjsPath');
      final nodeExe = _findNodeExe(apiDir);
      await _launchProcess(nodeExe, ['--max-old-space-size=2048', bundleMjsPath], apiDir);
      return;
    }

    // Check for compiled API (dist/index.js)
    final jsPath = '$apiDir${Platform.pathSeparator}dist${Platform.pathSeparator}index.js';
    if (File(jsPath).existsSync()) {
      debugPrint('[IPC] Found compiled API script: $jsPath');
      final nodeExe = _findNodeExe(apiDir);
      await _launchProcess(nodeExe, ['--max-old-space-size=2048', jsPath], apiDir);
      return;
    }

    // List available files for debugging
    debugPrint('[IPC] Available files in API dir:');
    try {
      for (final entity in Directory(apiDir).listSync()) {
        debugPrint('[IPC]   - ${entity.path}');
      }
    } catch (e) {
      debugPrint('[IPC]   (Cannot list: $e)');
    }

    throw Exception('API server not found in: $apiDir\n'
        'Expected: archoera-api.exe, archoera-api.mjs, bundle/archoera-api.mjs, or dist/index.js');
  }

  Future<void> _launchProcess(String executable, List<String> args, String workingDir) async {
    try {
      _apiProcess = await Process.start(
        executable,
        args,
        workingDirectory: workingDir,
        environment: {
          'ARCHOERA_PORT': '10721',
          'ARCHOERA_HOST': '127.0.0.1',
          'NODE_OPTIONS': '--max-old-space-size=2048',
        },
      );

      _apiProcess!.stderr.transform(utf8.decoder).listen((data) {
        debugPrint('[API stderr] $data');
      });

      _apiProcess!.stdout.transform(utf8.decoder).listen((data) {
        debugPrint('[API stdout] $data');
      });

      // Wait for server to be ready
      for (int i = 0; i < 30; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (await _healthCheck()) {
          _isReady = true;
          debugPrint('[IPC] API server ready');
          return;
        }
      }

      throw Exception('API server startup timeout');
    } catch (e) {
      debugPrint('[IPC] Failed to start API process: $e');
      rethrow;
    }
  }

  Future<bool> _healthCheck() async {
    try {
      final client = _httpClient ?? HttpClient();
      final request = await client
          .getUrl(Uri.parse('$_baseUrl/api/health'))
          .timeout(const Duration(seconds: 3));
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? queryParams]) async {
    if (!_isReady) await start();

    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: queryParams);
    final client = _httpClient ?? HttpClient();

    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw Exception('API error ${response.statusCode}: $body');
      }

      return jsonDecode(body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[IPC] GET $path failed: $e');
      rethrow;
    }
  }

  /// Simple GET request returning raw HTTP response
  Future<http.Response?> get(String path, [Map<String, String>? queryParams]) async {
    if (!_isReady) await start();

    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: queryParams);

    try {
      final response = await http.get(uri);
      return response;
    } catch (e) {
      debugPrint('[IPC] GET $path failed: $e');
      return null;
    }
  }

  // === Search ===
  Future<SearchResult> search(String query,
      {String type = 'song', int limit = 30, int offset = 0}) async {
    final results = await Future.wait([
      _searchProvider('netease', query, type, limit, offset),
      _searchProvider('kugou', query, type, limit, offset),
      _searchProvider('kuwo', query, type, limit, offset),
    ]);

    return SearchResult(
      songs: [...results[0].songs, ...results[1].songs, ...results[2].songs],
      albums: [...results[0].albums, ...results[1].albums, ...results[2].albums],
      artists: [...results[0].artists, ...results[1].artists, ...results[2].artists],
      playlists: [...results[0].playlists, ...results[1].playlists, ...results[2].playlists],
    );
  }

  Future<SearchResult> _searchProvider(
      String provider, String query, String type, int limit, int offset) async {
    try {
      final resp = await _get('/api/$provider/search', {
        'keyword': query,
        'type': type,
        'limit': limit.toString(),
        'offset': offset.toString(),
      });

      if (resp['success'] != true) return SearchResult.empty();
      return _parseSearchResult(resp['data'], provider);
    } catch (e) {
      debugPrint('[IPC] Search $provider failed: $e');
      return SearchResult.empty();
    }
  }

  SearchResult _parseSearchResult(dynamic data, String provider) {
    if (data == null) return SearchResult.empty();
    final d = data as Map<String, dynamic>;

    final songs = (d['songs'] as List<dynamic>? ?? [])
        .map((s) => _parseSong(s as Map<String, dynamic>, provider))
        .toList();
    final albums = (d['albums'] as List<dynamic>? ?? [])
        .map((a) => _parseAlbum(a as Map<String, dynamic>, provider))
        .toList();
    final artists = (d['artists'] as List<dynamic>? ?? [])
        .map((a) => _parseArtist(a as Map<String, dynamic>, provider))
        .toList();
    final playlists = (d['playlists'] as List<dynamic>? ?? [])
        .map((p) => _parsePlaylist(p as Map<String, dynamic>, provider))
        .toList();

    return SearchResult(songs: songs, albums: albums, artists: artists, playlists: playlists);
  }

  Song _parseSong(Map<String, dynamic> s, String provider) {
    return Song(
      id: s['id']?.toString() ?? '',
      title: s['title'] ?? s['name'] ?? 'Unknown',
      artist: s['artist'] ?? s['artistName'] ?? 'Unknown',
      album: s['album'] ?? s['albumName'],
      duration: s['duration'] != null
          ? Duration(milliseconds: (s['duration'] is int ? s['duration'] * 1000 : (s['duration'] as num).toInt() * 1000))
          : null,
      coverUrl: s['cover'] ?? s['coverUrl'] ?? s['albumCover'],
      provider: MusicProvider.values.firstWhere((p) => p.name == provider),
      hash: s['hash'],
      extraId: s['albumId']?.toString() ?? s['albumAudioId']?.toString(),
    );
  }

  Album _parseAlbum(Map<String, dynamic> a, String provider) {
    return Album(
      id: a['id']?.toString() ?? '',
      name: a['name'] ?? 'Unknown',
      artist: a['artist'] ?? a['artistName'] ?? '',
      coverUrl: a['cover'] ?? a['coverUrl'],
      publishTime: a['publishTime']?.toString(),
      provider: MusicProvider.values.firstWhere((p) => p.name == provider),
    );
  }

  Artist _parseArtist(Map<String, dynamic> a, String provider) {
    return Artist(
      id: a['id']?.toString() ?? '',
      name: a['name'] ?? 'Unknown',
      coverUrl: a['cover'] ?? a['coverUrl'] ?? a['img1v1Url'],
      description: a['description'],
      songCount: a['songCount'] ?? a['musicSize'],
      provider: MusicProvider.values.firstWhere((p) => p.name == provider),
    );
  }

  Playlist _parsePlaylist(Map<String, dynamic> p, String provider) {
    return Playlist(
      id: p['id']?.toString() ?? '',
      name: p['name'] ?? 'Unknown',
      coverUrl: p['cover'] ?? p['coverUrl'] ?? p['picUrl'],
      description: p['description'],
      creator: p['creator'] is String ? p['creator'] : p['creator']?['nickname']?.toString(),
      trackCount: p['trackCount'] ?? p['songCount'],
      provider: MusicProvider.values.firstWhere((pr) => pr.name == provider),
    );
  }

  // === Song URL ===
  Future<String?> getSongUrl(Song song) async {
    try {
      final provider = song.provider.name;
      final params = <String, String>{};

      if (song.provider == MusicProvider.kugou) {
        params['hash'] = song.hash ?? song.id;
        params['quality'] = '320';
        params['albumId'] = song.extraId ?? '0';
        params['albumAudioId'] = song.extraId ?? '0';
      } else if (song.provider == MusicProvider.kuwo) {
        params['id'] = song.id;
      } else {
        params['id'] = song.id;
      }

      final resp = await _get('/api/$provider/song/url', params);

      if (resp['success'] == true && resp['data'] != null) {
        return resp['data'].toString();
      }
      return null;
    } catch (e) {
      debugPrint('[IPC] getSongUrl failed: $e');
      return null;
    }
  }

  // === Lyrics ===
  Future<Lyric> getLyric(Song song) async {
    try {
      final provider = song.provider.name;
      final params = <String, String>{};

      if (song.provider == MusicProvider.kugou) {
        params['hash'] = song.hash ?? song.id;
        params['albumId'] = song.extraId ?? '0';
      } else {
        params['id'] = song.id;
      }

      final resp = await _get('/api/$provider/lyric', params);

      if (resp['success'] == true && resp['data'] != null) {
        final data = resp['data'] as Map<String, dynamic>;
        return LyricParser.parse(
          lrc: data['lrc'] as String? ?? '',
          tlyric: data['tlyric'] as String?,
          romalrc: data['romalrc'] as String?,
        );
      }
      return Lyric.empty();
    } catch (e) {
      debugPrint('[IPC] getLyric failed: $e');
      return Lyric.empty();
    }
  }

  // === Single provider search ===
  Future<SearchResult> searchProvider(
      String provider, String query, String type, int limit, int offset) async {
    try {
      final resp = await _get('/api/$provider/search', {
        'keyword': query,
        'type': type,
        'limit': limit.toString(),
        'offset': offset.toString(),
      });
      if (resp['success'] != true) return SearchResult.empty();
      return _parseSearchResult(resp['data'], provider);
    } catch (e) {
      return SearchResult.empty();
    }
  }

  void dispose() {
    _apiProcess?.kill();
    _apiProcess = null;
    _httpClient?.close();
    _httpClient = null;
    _isReady = false;
  }
}

class SearchResult {
  final List<Song> songs;
  final List<Album> albums;
  final List<Artist> artists;
  final List<Playlist> playlists;

  const SearchResult({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
    this.playlists = const [],
  });

  factory SearchResult.empty() => const SearchResult();

  bool get isEmpty => songs.isEmpty && albums.isEmpty && artists.isEmpty && playlists.isEmpty;
}
