import 'models.dart';

final _timeTag = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
final _metaTag = RegExp(r'^\[(ar|ti|al|by|offset|length|re|ve|au|#):(.*)\]\s*$',
    caseSensitive: false);

/// Parses LRC text. Lines may carry several time tags. Returns synced lyrics
/// when at least one timed line exists, otherwise null.
Lyrics? parseLrc(String text, {String source = 'imported'}) {
  final lines = <LyricLine>[];
  var offsetMs = 0;
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trimRight();
    final meta = _metaTag.firstMatch(line.trim());
    if (meta != null) {
      if (meta.group(1)!.toLowerCase() == 'offset') {
        offsetMs = int.tryParse(meta.group(2)!.trim()) ?? 0;
      }
      continue;
    }
    final tags = _timeTag.allMatches(line).toList();
    if (tags.isEmpty) continue;
    final lyric = line.substring(tags.last.end).trim();
    for (final t in tags) {
      final min = int.parse(t.group(1)!);
      final sec = int.parse(t.group(2)!);
      final frac = t.group(3);
      var ms = 0;
      if (frac != null) {
        ms = switch (frac.length) {
          1 => int.parse(frac) * 100,
          2 => int.parse(frac) * 10,
          _ => int.parse(frac),
        };
      }
      final total = min * 60000 + sec * 1000 + ms - offsetMs;
      lines.add(LyricLine(Duration(milliseconds: total < 0 ? 0 : total), lyric));
    }
  }
  if (lines.isEmpty) return null;
  lines.sort((a, b) => a.time.compareTo(b.time));
  return Lyrics(kind: LyricsKind.synced, lines: lines, source: source);
}

Lyrics plainLyrics(String text, {String source = 'lrclib'}) => Lyrics(
      kind: LyricsKind.plain,
      source: source,
      lines: [
        for (final l in text.split(RegExp(r'\r?\n'))) LyricLine(Duration.zero, l.trim()),
      ],
    );
