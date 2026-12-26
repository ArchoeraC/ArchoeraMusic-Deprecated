import 'package:equatable/equatable.dart';

class LyricLine {
  final Duration timestamp;
  final String text;
  final String? translation;
  final String? romaji;

  const LyricLine({
    required this.timestamp,
    required this.text,
    this.translation,
    this.romaji,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LyricLine &&
          timestamp == other.timestamp &&
          text == other.text;

  @override
  int get hashCode => timestamp.hashCode ^ text.hashCode;
}

class Lyric extends Equatable {
  final List<LyricLine> lines;
  final bool isSynced;

  const Lyric({required this.lines, this.isSynced = true});

  factory Lyric.empty() => const Lyric(lines: [], isSynced: false);

  LyricLine? getLineAt(Duration position) {
    if (lines.isEmpty) return null;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (position >= lines[i].timestamp) return lines[i];
    }
    return null;
  }

  int getCurrentIndex(Duration position) {
    if (lines.isEmpty) return -1;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (position >= lines[i].timestamp) return i;
    }
    return -1;
  }

  @override
  List<Object?> get props => [lines];
}
