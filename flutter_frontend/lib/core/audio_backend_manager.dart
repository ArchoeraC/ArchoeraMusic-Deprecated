/// Audio backend manager with hot-swapping support
/// Allows switching between FFmpeg (media_kit) and AudioCore (C++ native) at runtime
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'audio_backend.dart';
import 'audio_backend_media_kit.dart';
import 'audio_backend_audio_core.dart';

class AudioBackendManager {
  static AudioBackendManager? _instance;
  AudioBackendInterface? _currentBackend;
  AudioBackend _preferredBackend = AudioBackend.mediaKit;
  final StreamController<AudioBackend> _backendChangeController = StreamController<AudioBackend>.broadcast();

  AudioBackendManager._();

  static AudioBackendManager get instance => _instance ??= AudioBackendManager._();

  /// Current backend type
  AudioBackend get currentBackendType => _currentBackend?.backendType ?? AudioBackend.mediaKit;

  /// Current backend name
  String get currentBackendName => _currentBackend?.backendName ?? 'None';

  /// Preferred backend (used for initialization)
  AudioBackend get preferredBackend => _preferredBackend;

  /// Backend change stream
  Stream<AudioBackend> get backendChangeStream => _backendChangeController.stream;

  /// Current backend state stream
  Stream<AudioState>? get stateStream => _currentBackend?.stateStream;

  /// Current state
  AudioState? get currentState => _currentBackend?.currentState;

  /// Initialize with preferred backend
  Future<void> initialize({AudioBackend preferred = AudioBackend.mediaKit}) async {
    _preferredBackend = preferred;
    await _switchBackend(preferred);
  }

  /// Hot-swap to a different backend
  Future<void> switchBackend(AudioBackend newBackend) async {
    if (_currentBackend?.backendType == newBackend) {
      debugPrint('[AudioManager] Already using ${newBackend}');
      return;
    }

    debugPrint('[AudioManager] Switching from ${_currentBackend?.backendName} to $newBackend');

    // Preserve current state
    final oldState = _currentBackend?.currentState;
    final oldUrl = _currentBackend?.currentState.duration != Duration.zero ? null : null; // TODO: track current URL

    // Dispose old backend
    await _currentBackend?.dispose();
    _currentBackend = null;

    // Initialize new backend
    await _switchBackend(newBackend);

    // Notify listeners
    _backendChangeController.add(newBackend);

    // Restore state if possible
    if (oldState != null && oldState.isPlaying) {
      // Note: URL restoration requires tracking the current song URL separately
      debugPrint('[AudioManager] Backend switched - state reset required');
    }
  }

  Future<void> _switchBackend(AudioBackend backend) async {
    AudioBackendInterface newBackend;

    switch (backend) {
      case AudioBackend.mediaKit:
        newBackend = MediaKitBackend();
        break;
      case AudioBackend.audioCore:
        newBackend = AudioCoreBackend();
        break;
    }

    // Check availability
    final available = await newBackend.isAvailable();
    if (!available) {
      debugPrint('[AudioManager] Backend ${backend} not available, falling back to mediaKit');
      if (backend != AudioBackend.mediaKit) {
        newBackend = MediaKitBackend();
      } else {
        throw Exception('No audio backend available');
      }
    }

    await newBackend.initialize();
    _currentBackend = newBackend;
    debugPrint('[AudioManager] Initialized: ${newBackend.backendName}');
  }

  /// Get available backends
  Future<Map<AudioBackend, bool>> getAvailableBackends() async {
    final results = <AudioBackend, bool>{};

    for (final backend in AudioBackend.values) {
      AudioBackendInterface instance;
      switch (backend) {
        case AudioBackend.mediaKit:
          instance = MediaKitBackend();
          break;
        case AudioBackend.audioCore:
          instance = AudioCoreBackend();
          break;
      }

      results[backend] = await instance.isAvailable();
    }

    return results;
  }

  // Delegate methods to current backend
  Future<void> open(String url) => _currentBackend?.open(url) ?? Future.value();
  Future<void> play() => _currentBackend?.play() ?? Future.value();
  Future<void> pause() => _currentBackend?.pause() ?? Future.value();
  Future<void> stop() => _currentBackend?.stop() ?? Future.value();
  Future<void> seek(Duration position) => _currentBackend?.seek(position) ?? Future.value();
  Future<void> setVolume(double volume) => _currentBackend?.setVolume(volume) ?? Future.value();
  Future<void> setSpeed(double speed) => _currentBackend?.setSpeed(speed) ?? Future.value();

  Future<void> dispose() async {
    await _currentBackend?.dispose();
    await _backendChangeController.close();
    _instance = null;
  }
}