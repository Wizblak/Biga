/// Turns messy file names like `Coldplay_-_Paradise__Official_Video_` into
/// a readable title and, when possible, an artist.
class CleanTitle {
  const CleanTitle(this.title, this.artist);
  final String title;
  final String? artist;
}

const _noise = [
  'official music video',
  'official video',
  'official audio',
  'official lyric video',
  'official lyrics video',
  'lyric video',
  'lyrics video',
  'lyrics',
  'audio',
  'video',
  'visualizer',
  'visualiser',
  'hd',
  'hq',
  '4k',
  'mp3',
];

String _stripExtension(String name) {
  final dot = name.lastIndexOf('.');
  if (dot > 0 && name.length - dot <= 5) return name.substring(0, dot);
  return name;
}

String _tidy(String s) {
  var out = s.replaceAll(RegExp(r'[_]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  // Remove bracketed noise such as (Official Video) or [Lyrics].
  out = out.replaceAllMapped(RegExp(r'[\(\[]([^\)\]]*)[\)\]]'), (m) {
    final inner = m.group(1)!.toLowerCase().trim();
    final isNoise = _noise.any((n) => inner == n || inner.startsWith('$n ') || inner.endsWith(' $n'));
    return isNoise ? '' : m.group(0)!;
  });
  // Remove trailing bare noise words: "Paradise Official Video".
  var changed = true;
  while (changed) {
    changed = false;
    final lower = out.toLowerCase();
    for (final n in _noise) {
      if (lower.endsWith(' $n')) {
        out = out.substring(0, out.length - n.length - 1).trimRight();
        changed = true;
        break;
      }
    }
  }
  out = out.replaceAll(RegExp(r'[\s\-–—:|]+$'), '').replaceAll(RegExp(r'^[\s\-–—:|]+'), '');
  // Restore apostrophes lost to underscores: "Can t" -> "Can't", "It s" -> "It's".
  out = out.replaceAllMapped(
    RegExp(
      r"\b(can|don|won|isn|ain|aren|didn|doesn|couldn|wouldn|shouldn|wasn|weren|haven|hasn)\s+t\b",
      caseSensitive: false,
    ),
    (m) => "${m.group(1)}'t",
  );
  out = out.replaceAllMapped(
    RegExp(r"\b(it|that|what|there|he|she|let|who|where)\s+s\b", caseSensitive: false),
    (m) => "${m.group(1)}'s",
  );
  out = out.replaceAllMapped(
    RegExp(r"\b(i)\s+(m|ll|ve|d)\b", caseSensitive: false),
    (m) => "${m.group(1)}'${m.group(2)}",
  );
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Cleans [raw] (a tag title or file name). If [hasArtistTag] is false and
/// the name looks like `Artist - Title`, the artist is split out.
CleanTitle cleanTitle(String raw, {bool hasArtistTag = true}) {
  final base = _tidy(_stripExtension(raw));
  if (base.isEmpty) return CleanTitle(raw.trim().isEmpty ? 'Untitled' : raw.trim(), null);
  if (!hasArtistTag) {
    final parts = base.split(RegExp(r'\s+[-–—]\s+'));
    if (parts.length >= 2) {
      final artist = _tidy(parts.first);
      final title = _tidy(parts.sublist(1).join(' - '));
      if (artist.isNotEmpty && title.isNotEmpty) return CleanTitle(title, artist);
    }
  }
  return CleanTitle(base, null);
}

/// MediaStore reports missing artists as `<unknown>`.
bool isUnknownTag(String? value) {
  if (value == null) return true;
  final v = value.trim().toLowerCase();
  return v.isEmpty || v == '<unknown>' || v == 'unknown' || v == 'unknown artist';
}

/// ID3v1 genre numbers, still found in many MP3s as "(17)" or "17".
const _id3Genres = [
  'Blues',
  'Classic Rock',
  'Country',
  'Dance',
  'Disco',
  'Funk',
  'Grunge',
  'Hip-Hop',
  'Jazz',
  'Metal',
  'New Age',
  'Oldies',
  'Other',
  'Pop',
  'R&B',
  'Rap',
  'Reggae',
  'Rock',
  'Techno',
  'Industrial',
  'Alternative',
  'Ska',
  'Death Metal',
  'Pranks',
  'Soundtrack',
  'Euro-Techno',
  'Ambient',
  'Trip-Hop',
  'Vocal',
  'Jazz+Funk',
  'Fusion',
  'Trance',
  'Classical',
  'Instrumental',
  'Acid',
  'House',
  'Game',
  'Sound Clip',
  'Gospel',
  'Noise',
  'Alternative Rock',
  'Bass',
  'Soul',
  'Punk',
  'Space',
  'Meditative',
  'Instrumental Pop',
  'Instrumental Rock',
  'Ethnic',
  'Gothic',
  'Darkwave',
  'Techno-Industrial',
  'Electronic',
  'Pop-Folk',
  'Eurodance',
  'Dream',
  'Southern Rock',
  'Comedy',
  'Cult',
  'Gangsta',
  'Top 40',
  'Christian Rap',
  'Pop/Funk',
  'Jungle',
  'Native American',
  'Cabaret',
  'New Wave',
  'Psychedelic',
  'Rave',
  'Showtunes',
  'Trailer',
  'Lo-Fi',
  'Tribal',
  'Acid Punk',
  'Acid Jazz',
  'Polka',
  'Retro',
  'Musical',
  'Rock & Roll',
  'Hard Rock',
];

/// Cleans a genre tag: maps ID3 numbers, keeps the first of several genres,
/// and returns '' for missing values.
String cleanGenre(String? raw) {
  if (raw == null) return '';
  var g = raw.split(RegExp(r'[;/\u0000]')).first.trim();
  final numeric = RegExp(r'^\(?(\d{1,3})\)?(.*)$').firstMatch(g);
  if (numeric != null) {
    final rest = numeric.group(2)!.trim();
    if (rest.isNotEmpty) {
      g = rest;
    } else {
      final n = int.parse(numeric.group(1)!);
      g = n < _id3Genres.length ? _id3Genres[n] : '';
    }
  }
  if (isUnknownTag(g) || g.toLowerCase() == 'other' || g.toLowerCase() == 'genre') return '';
  return g;
}
