import 'package:equatable/equatable.dart';

enum MusicProvider { netease, kugou, kuwo }

enum AudioQuality { standard, high, lossless, hires }

class Song extends Equatable {
  final String id;
  final String title;
  final String artist;
  final String? album;
  final Duration? duration;
  final String? coverUrl;
  final String? url;
  final MusicProvider provider;
  final AudioQuality quality;
  final String? hash; // Kugou uses hash
  final String? extraId; // Extra ID for API calls

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    this.duration,
    this.coverUrl,
    this.url,
    required this.provider,
    this.quality = AudioQuality.standard,
    this.hash,
    this.extraId,
  });

  String get providerName {
    switch (provider) {
      case MusicProvider.netease:
        return '网易云';
      case MusicProvider.kugou:
        return '酷狗';
      case MusicProvider.kuwo:
        return '酷我';
    }
  }

  String get displayDuration {
    if (duration == null) return '--:--';
    final m = duration!.inMinutes;
    final s = duration!.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Song copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    Duration? duration,
    String? coverUrl,
    String? url,
    MusicProvider? provider,
    AudioQuality? quality,
    String? hash,
    String? extraId,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      coverUrl: coverUrl ?? this.coverUrl,
      url: url ?? this.url,
      provider: provider ?? this.provider,
      quality: quality ?? this.quality,
      hash: hash ?? this.hash,
      extraId: extraId ?? this.extraId,
    );
  }

  @override
  List<Object?> get props => [id, provider];

  @override
  bool get stringify => true;
}
