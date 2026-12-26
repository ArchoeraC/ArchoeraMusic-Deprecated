import 'package:equatable/equatable.dart';
import 'song.dart';

class Artist extends Equatable {
  final String id;
  final String name;
  final String? coverUrl;
  final String? description;
  final int? songCount;
  final List<Song>? songs;
  final MusicProvider provider;

  const Artist({
    required this.id,
    required this.name,
    this.coverUrl,
    this.description,
    this.songCount,
    this.songs,
    required this.provider,
  });

  @override
  List<Object?> get props => [id, provider];
}
