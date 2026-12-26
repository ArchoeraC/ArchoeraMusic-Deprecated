/// AudioCore (Native C++) audio backend implementation
/// Uses FFI to call native C++ decoder
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'audio_backend.dart';

// FFI bindings for AudioCore
final class AudioCoreBindings {
  late final DynamicLibrary _lib;
  late final int _playerId;

  // Function pointers
  late final int Function() _createPlayer;
  late final void Function(int) _destroyPlayer;
  late final void Function(int, Pointer<Utf8>) _openUrl;
  late final void Function(int) _play;
  late final void Function(int) _pause;
  late final void Function(int) _stop;
  late final void Function(int, double) _seek;
  late final void Function(int, double) _setVolume;
  late final void Function(int, double) _setSpeed;
  late final double Function(int) _getPosition;
  late final double Function(int) _getDuration;
  late final int Function(int) _isPlaying;
  late final int Function(int) _isBuffering;

  AudioCoreBindings() {
    _loadLibrary();
  }

  void _loadLibrary() {
    // Find DLL path
    final dllName = Platform.isWindows ? 'ArchoeraCore.dll' : 'archoera_core.so';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final dllPath = '$exeDir${Platform.pathSeparator}$dllName';

    try {
      _lib = DynamicLibrary.open(dllPath);
      debugPrint('[AudioCore] Loaded: $dllPath');
    } catch (e) {
      debugPrint('[AudioCore] Failed to load: $dllPath - $e');
      throw Exception('AudioCore DLL not found: $dllPath');
    }

    // Bind functions
    _createPlayer = _lib.lookupFunction<Int32 Function(), int Function()>('audio_core_create_player');
    _destroyPlayer = _lib.lookupFunction<Void Function(Int32), void Function(int)>('audio_core_destroy_player');
    _openUrl = _lib.lookupFunction<Void Function(Int32, Pointer<Utf8>), void Function(int, Pointer<Utf8>)>('audio_core_open_url');
    _play = _lib.lookupFunction<Void Function(Int32), void Function(int)>('audio_core_play');
    _pause = _lib.lookupFunction<Void Function(Int32), void Function(int)>('audio_core_pause');
    _stop = _lib.lookupFunction<Void Function(Int32), void Function(int)>('audio_core_stop');
    _seek = _lib.lookupFunction<Void Function(Int32, Double), void Function(int, double)>('audio_core_seek');
    _setVolume = _lib.lookupFunction<Void Function(Int32, Double), void Function(int, double)>('audio_core_set_volume');
    _setSpeed = _lib.lookupFunction<Void Function(Int32, Double), void Function(int, double)>('audio_core_set_speed');
    _getPosition = _lib.lookupFunction<Double Function(Int32), double Function(int)>('audio_core_get_position');
    _getDuration = _lib.lookupFunction<Double Function(Int32), double Function(int)>('audio_core_get_duration');
    _isPlaying = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('audio_core_is_playing');
    _isBuffering = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('audio_core_is_buffering');

    _playerId = _createPlayer();
  }

  void openUrl(String url) {
    final ptr = url.toNativeUtf8();
    _openUrl(_playerId, ptr);
    calloc.free(ptr);
  }

  void play() => _play(_playerId);
  void pause() => _pause(_playerId);
  void stop() => _stop(_playerId);
  void seek(double seconds) => _seek(_playerId, seconds);
  void setVolume(double vol) => _setVolume(_playerId, vol);
  void setSpeed(double speed) => _setSpeed(_playerId, speed);

  double getPosition() => _getPosition(_playerId);
  double getDuration() => _getDuration(_playerId);
  bool isPlaying() => _isPlaying(_playerId) != 0;
  bool isBuffering() => _isBuffering(_playerId) != 0;

  void dispose() {
    _destroyPlayer(_playerId);
  }
}

class AudioCoreBackend implements AudioBackendInterface {
  AudioCoreBindings? _bindings;
  final StreamController<AudioState> _stateController = StreamController<AudioState>.broadcast();
  AudioState _currentState = const AudioState();
  bool _initialized = false;
  Timer? _pollTimer;

  @override
  AudioBackend get backendType => AudioBackend.audioCore;

  @override
  String get backendName => 'AudioCore (Native C++)';

  @override
  Stream<AudioState> get stateStream => _stateController.stream;

  @override
  AudioState get currentState => _currentState;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _bindings = AudioCoreBindings();
      _initialized = true;

      // Start polling for state updates (AudioCore doesn't have event stream)
      _pollTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        _pollState();
      });
    } catch (e) {
      debugPrint('[AudioCore] Initialization failed: $e');
      _updateState(error: 'AudioCore init failed: $e');
    }
  }

  void _pollState() {
    if (_bindings == null) return;

    final position = Duration(milliseconds: (_bindings!.getPosition() * 1000).toInt());
    final duration = Duration(milliseconds: (_bindings!.getDuration() * 1000).toInt());
    final isPlaying = _bindings!.isPlaying();
    final isBuffering = _bindings!.isBuffering();

    _updateState(
      position: position,
      duration: duration,
      isPlaying: isPlaying,
      isBuffering: isBuffering,
    );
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
    if (_bindings == null) {
      _updateState(error: 'AudioCore not initialized');
      return;
    }

    try {
      _bindings!.openUrl(url);
      _updateState(error: null);
    } catch (e) {
      _updateState(error: 'Failed to open: $e');
    }
  }

  @override
  Future<void> play() async {
    _bindings?.play();
  }

  @override
  Future<void> pause() async {
    _bindings?.pause();
  }

  @override
  Future<void> stop() async {
    _bindings?.stop();
    _updateState(
      position: Duration.zero,
      duration: Duration.zero,
      isPlaying: false,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    _bindings?.seek(position.inMilliseconds / 1000.0);
  }

  @override
  Future<void> setVolume(double volume) async {
    _bindings?.setVolume(volume);
    _updateState(volume: volume);
  }

  @override
  Future<void> setSpeed(double speed) async {
    _bindings?.setSpeed(speed);
    _updateState(speed: speed);
  }

  @override
  Future<void> dispose() async {
    _pollTimer?.cancel();
    _bindings?.dispose();
    await _stateController.close();
    _initialized = false;
  }

  @override
  Future<bool> isAvailable() async {
    final dllName = Platform.isWindows ? 'ArchoeraCore.dll' : 'archoera_core.so';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final dllPath = '$exeDir${Platform.pathSeparator}$dllName';
    return File(dllPath).existsSync();
  }
}