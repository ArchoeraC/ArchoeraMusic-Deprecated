/// MediaKit (FFmpeg) audio backend implementation
library;

import 'dart:async';
import 'package:media_kit/media_kit.dart';
import 'audio_backend.dart';

class MediaKitBackend implements AudioBackendInterface {
  late final Player _player;
  final StreamController<AudioState> _stateController = StreamController<AudioState>.broadcast();
  AudioState _currentState = const AudioState();
  bool _initialized = false;

  @override
  AudioBackend get backendType => AudioBackend.mediaKit;

  @override
  String get backendName => 'MediaKit (FFmpeg)';

  @override
  Stream<AudioState> get stateStream => _stateController.stream;

  @override
  AudioState get currentState => _currentState;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    // Initialize media_kit
    MediaKit.ensureInitialized();

    _player = Player(
      configuration: const PlayerConfiguration(
        title: 'Archoera Music',
        logLevel: MPVLogLevel.warn,
      ),
    );

    // Listen to position updates
    _player.stream.position.listen((pos) {
      _updateState(position: pos);
    });

    _player.stream.duration.listen((dur) {
      _updateState(duration: dur);
    });

    _player.stream.buffer.listen((pos) {
      _updateState(bufferedPosition: pos);
    });

    _player.stream.playing.listen((playing) {
      _updateState(isPlaying: playing);
    });

    _player.stream.buffering.listen((buffering) {
      _updateState(isBuffering: buffering);
    });

    _player.stream.error.listen((err) {
      if (err.isNotEmpty) {
        _updateState(error: 'MediaKit error: $err');
      }
    });

    _initialized = true;
  }

  void _updateState({
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    bool? isPlaying,
    bool? isBuffering,
    double? volume,
    double? speed,
    String? error,
  }) {
    _currentState = _currentState.copyWith(
      position: position,
      duration: duration,
      bufferedPosition: bufferedPosition,
      isPlaying: isPlaying,
      isBuffering: isBuffering,
      volume: volume,
      speed: speed,
      error: error,
    );
    _stateController.add(_currentState);
  }

  @override
  Future<void> open(String url) async {
    try {
      await _player.open(Media(url));
      _updateState(error: null);
    } catch (e) {
      _updateState(error: 'Failed to open: $e');
    }
  }

  @override
  Future<void> play() async {
    await _player.play();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    _updateState(
      position: Duration.zero,
      duration: Duration.zero,
      isPlaying: false,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume * 100);
    _updateState(volume: volume);
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setRate(speed);
    _updateState(speed: speed);
  }

  @override
  Future<void> dispose() async {
    await _player.dispose();
    await _stateController.close();
    _initialized = false;
  }

  @override
  Future<bool> isAvailable() async {
    // MediaKit is always available if media_kit package is installed
    return true;
  }
}