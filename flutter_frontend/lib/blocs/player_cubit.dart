import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/models.dart';
import '../core/ipc_service.dart';
import '../core/audio_backend.dart';
import '../core/audio_backend_manager.dart';

// === State ===
enum PlaybackMode { sequential, loopAll, loopOne, shuffle }
enum PlayerTab { none, playing, lyrics }

class PlayerState {
  final Song? currentSong;
  final List<Song> queue;
  final int queueIndex;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final PlaybackMode playbackMode;
  final Lyric lyric;
  final bool isLoading;
  final String? error;
  final double volume;
  final double speed;
  final AudioBackend audioBackend;

  const PlayerState({
    this.currentSong,
    this.queue = const [],
    this.queueIndex = -1,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.playbackMode = PlaybackMode.sequential,
    this.lyric = const Lyric(lines: []),
    this.isLoading = false,
    this.error,
    this.volume = 1.0,
    this.speed = 1.0,
    this.audioBackend = AudioBackend.mediaKit,
  });

  PlayerState copyWith({
    Song? currentSong,
    List<Song>? queue,
    int? queueIndex,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    PlaybackMode? playbackMode,
    Lyric? lyric,
    bool? isLoading,
    String? error,
    double? volume,
    double? speed,
    AudioBackend? audioBackend,
  }) {
    return PlayerState(
      currentSong: currentSong ?? this.currentSong,
      queue: queue ?? this.queue,
      queueIndex: queueIndex ?? this.queueIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      playbackMode: playbackMode ?? this.playbackMode,
      lyric: lyric ?? this.lyric,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      volume: volume ?? this.volume,
      speed: speed ?? this.speed,
      audioBackend: audioBackend ?? this.audioBackend,
    );
  }

  bool get hasSong => currentSong != null;
  bool get hasQueue => queue.isNotEmpty;

  Song? get nextSong {
    if (queue.isEmpty || queueIndex < 0) return null;
    switch (playbackMode) {
      case PlaybackMode.loopOne:
        return currentSong;
      case PlaybackMode.shuffle:
        final idx = DateTime.now().millisecond % queue.length;
        return queue[idx];
      default:
        final next = queueIndex + 1;
        return next < queue.length ? queue[next] : null;
    }
  }

  Song? get previousSong {
    if (queue.isEmpty || queueIndex < 0) return null;
    if (playbackMode == PlaybackMode.loopOne) return currentSong;
    final prev = queueIndex - 1;
    return prev >= 0 ? queue[prev] : null;
  }
}

// === Cubit ===
class PlayerCubit extends Cubit<PlayerState> {
  final AudioBackendManager _audioManager = AudioBackendManager.instance;
  final IpcService _ipc = IpcService.instance;
  String? _currentUrl;

  PlayerCubit() : super(const PlayerState()) {
    _initPlayer();
  }

  void _initPlayer() {
    // Initialize audio backend
    _audioManager.initialize(preferred: AudioBackend.mediaKit);

    // Listen to backend changes
    _audioManager.backendChangeStream.listen((backend) {
      emit(state.copyWith(audioBackend: backend));
    });

    // Listen to audio state
    _audioManager.stateStream?.listen((audioState) {
      emit(state.copyWith(
        position: audioState.position,
        duration: audioState.duration,
        bufferedPosition: audioState.bufferedPosition,
        isPlaying: audioState.isPlaying,
        volume: audioState.volume,
        speed: audioState.speed,
        error: audioState.error,
      ));

      // Handle song end
      if (audioState.position >= audioState.duration && audioState.duration > Duration.zero) {
        _handleSongEnd();
      }
    });
  }

  /// Switch audio backend at runtime
  Future<void> switchAudioBackend(AudioBackend newBackend) async {
    emit(state.copyWith(isLoading: true));

    try {
      await _audioManager.switchBackend(newBackend);

      // Restore volume and speed
      await _audioManager.setVolume(state.volume);
      await _audioManager.setSpeed(state.speed);

      // If there's a current song, reopen it
      if (_currentUrl != null) {
        await _audioManager.open(_currentUrl!);
        if (state.isPlaying) {
          await _audioManager.play();
        }
      }

      emit(state.copyWith(isLoading: false, audioBackend: newBackend));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Backend switch failed: $e'));
    }
  }

  Future<void> playSong(Song song, {List<Song>? queue, int? index}) async {
    emit(state.copyWith(isLoading: true, error: null));

    try {
      // Get URL
      final url = await _ipc.getSongUrl(song);
      if (url == null || url.isEmpty) {
        emit(state.copyWith(isLoading: false, error: '无法获取播放链接'));
        return;
      }

      _currentUrl = url;
      final updatedSong = song.copyWith(url: url);
      final newQueue = queue ?? [updatedSong];
      final newIndex = index ?? 0;

      // Open and play
      await _audioManager.open(url);
      await _audioManager.play();

      // Restore volume & speed
      await _audioManager.setVolume(state.volume);
      await _audioManager.setSpeed(state.speed);

      emit(state.copyWith(
        currentSong: updatedSong,
        queue: newQueue,
        queueIndex: newIndex,
        isPlaying: true,
        isLoading: false,
      ));

      // Fetch lyrics in background
      _fetchLyric(updatedSong);
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: '播放失败: $e'));
    }
  }

  Future<void> _fetchLyric(Song song) async {
    try {
      final lyric = await _ipc.getLyric(song);
      emit(state.copyWith(lyric: lyric));
    } catch (_) {
      // Ignore lyric errors
    }
  }

  Future<void> togglePlay() async {
    if (state.currentSong == null) return;
    if (state.isPlaying) {
      await _audioManager.pause();
    } else {
      await _audioManager.play();
    }
  }

  Future<void> seekTo(Duration position) async {
    await _audioManager.seek(position);
  }

  Future<void> playNext() async {
    final next = state.nextSong;
    if (next != null) {
      await playSong(next, queue: state.queue, index: state.queueIndex + 1);
    }
  }

  Future<void> playPrevious() async {
    // If position > 3s, restart current song
    if (state.position.inSeconds > 3) {
      await _audioManager.seek(Duration.zero);
      return;
    }
    final prev = state.previousSong;
    if (prev != null) {
      await playSong(prev, queue: state.queue, index: state.queueIndex - 1);
    }
  }

  void togglePlaybackMode() {
    final modes = PlaybackMode.values;
    final current = modes.indexOf(state.playbackMode);
    final next = modes[(current + 1) % modes.length];
    emit(state.copyWith(playbackMode: next));
  }

  Future<void> setVolume(double vol) async {
    await _audioManager.setVolume(vol);
    emit(state.copyWith(volume: vol));
  }

  Future<void> setSpeed(double speed) async {
    await _audioManager.setSpeed(speed);
    emit(state.copyWith(speed: speed));
  }

  void _handleSongEnd() {
    switch (state.playbackMode) {
      case PlaybackMode.loopOne:
        _audioManager.seek(Duration.zero);
        _audioManager.play();
        break;
      case PlaybackMode.loopAll:
        final next = state.queueIndex + 1;
        if (next < state.queue.length) {
          playSong(state.queue[next], queue: state.queue, index: next);
        } else if (state.queue.isNotEmpty) {
          playSong(state.queue[0], queue: state.queue, index: 0);
        }
        break;
      case PlaybackMode.shuffle:
        if (state.queue.isNotEmpty) {
          final idx = DateTime.now().millisecond % state.queue.length;
          playSong(state.queue[idx], queue: state.queue, index: idx);
        }
        break;
      case PlaybackMode.sequential:
        final next = state.queueIndex + 1;
        if (next < state.queue.length) {
          playSong(state.queue[next], queue: state.queue, index: next);
        }
        break;
    }
  }

  void addToQueue(Song song) {
    final newQueue = [...state.queue, song];
    emit(state.copyWith(queue: newQueue));
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= state.queue.length) return;
    final newQueue = [...state.queue]..removeAt(index);
    int newIndex = state.queueIndex;
    if (index < newIndex) newIndex--;
    emit(state.copyWith(queue: newQueue, queueIndex: newIndex));
  }

  void clearQueue() {
    emit(state.copyWith(queue: [], queueIndex: -1));
  }

  @override
  Future<void> close() {
    _audioManager.dispose();
    return super.close();
  }
}
