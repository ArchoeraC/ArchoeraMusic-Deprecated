import 'package:equatable/equatable.dart';
import 'song.dart';

class Album extends Equatable {
  final String id;
  final String name;
  final String artist;
  final String? coverUrl;
  final String? publishTime;
  final List<Song>? songs;
  final MusicProvider provider;

  const Album({
    required this.id,
    required this.name,
    required this.artist,
    this.coverUrl,
    this.publishTime,
    this.songs,
    required this.provider,
  });

  @override
  List<Object?> get props => [id, provider];
}
