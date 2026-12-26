import '../models/models.dart';

class LyricParser {
  /// Parse LRC format lyrics with optional translation and romaji
  static Lyric parse({
    required String lrc,
    String? tlyric,
    String? romalrc,
  }) {
    if (lrc.trim().isEmpty) return Lyric.empty();

    final mainLines = _parseLrc(lrc);
    if (mainLines.isEmpty) return Lyric.empty();

    final transMap = tlyric != null ? _parseLrcToMap(tlyric) : <Duration, String>{};
    final romaMap = romalrc != null ? _parseLrcToMap(romalrc) : <Duration, String>{};

    final lines = mainLines.map((entry) {
      return LyricLine(
        timestamp: entry.key,
        text: entry.value,
        translation: transMap[entry.key],
        romaji: romaMap[entry.key],
      );
    }).toList();

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return Lyric(lines: lines);
  }

  static List<MapEntry<Duration, String>> _parseLrc(String lrc) {
    final lines = <MapEntry<Duration, String>>[];
    final regex = RegExp(r'\[(\d{2}):(\d{2})\.(\d{2,3})\](.*)');

    for (final line in lrc.split('\n')) {
      final match = regex.firstMatch(line.trim());
      if (match != null) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final ms = match.group(3)!;
        final milliseconds = ms.length == 2
            ? int.parse(ms) * 10
            : int.parse(ms);
        final timestamp = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: milliseconds,
        );
        final text = match.group(4)?.trim() ?? '';
        if (text.isNotEmpty) {
          lines.add(MapEntry(timestamp, text));
        }
      }
    }

    lines.sort((a, b) => a.key.compareTo(b.key));
    return lines;
  }

  static Map<Duration, String> _parseLrcToMap(String lrc) {
    final result = <Duration, String>{};
    for (final entry in _parseLrc(lrc)) {
      result[entry.key] = entry.value;
    }
    return result;
  }
}
