/// Audio backend abstraction interface
/// Supports hot-swapping between FFmpeg (media_kit) and AudioCore (C++ native)
library;

import 'package:flutter/foundation.dart';

/// Audio backend types
enum AudioBackend {
  mediaKit,    // FFmpeg-based (default, most compatible)
  audioCore,   // Native C++ decoder (experimental)
}

/// Audio player state
class AudioState {
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final bool isPlaying;
  final bool isBuffering;
  final double volume;
  final double speed;
  final String? error;

  const AudioState({
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.isPlaying = false,
    this.isBuffering = false,
    this.volume = 1.0,
    this.speed = 1.0,
    this.error,
  });

  AudioState copyWith({
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    bool? isPlaying,
    bool? isBuffering,
    double? volume,
    double? speed,
    String? error,
  }) {
    return AudioState(
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      volume: volume ?? this.volume,
      speed: speed ?? this.speed,
      error: error,
    );
  }
}

/// Abstract audio backend interface
abstract class AudioBackendInterface {
  AudioBackend get backendType;
  String get backendName;

  /// State stream
  Stream<AudioState> get stateStream;

  /// Current state
  AudioState get currentState;

  /// Initialize backend
  Future<void> initialize();

  /// Open and play audio from URL
  Future<void> open(String url);

  /// Play
  Future<void> play();

  /// Pause
  Future<void> pause();

  /// Stop
  Future<void> stop();

  /// Seek to position
  Future<void> seek(Duration position);

  /// Set volume (0.0 - 1.0)
  Future<void> setVolume(double volume);

  /// Set playback speed (0.5 - 2.0)
  Future<void> setSpeed(double speed);

  /// Dispose backend
  Future<void> dispose();

  /// Check if backend is available
  Future<bool> isAvailable();
}