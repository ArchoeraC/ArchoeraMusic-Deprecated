import 'package:equatable/equatable.dart';
import 'song.dart';

class Playlist extends Equatable {
  final String id;
  final String name;
  final String? coverUrl;
  final String? description;
  final String? creator;
  final int? trackCount;
  final List<Song>? songs;
  final MusicProvider provider;

  const Playlist({
    required this.id,
    required this.name,
    this.coverUrl,
    this.description,
    this.creator,
    this.trackCount,
    this.songs,
    required this.provider,
  });

  @override
  List<Object?> get props => [id, provider];
}
