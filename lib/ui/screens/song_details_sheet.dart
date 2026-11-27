import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../domain/library_index.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';

void showSongDetails(BuildContext context, Song song) => showBigaSheet(context, (ctx) => _SongDetails(song: song));

String formatDate(int ms) {
  if (ms <= 0) return 'Unknown';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String formatName(String? mime, String? path) {
  final ext = (path ?? '').contains('.') ? path!.substring(path.lastIndexOf('.') + 1).toUpperCase() : '';
  if (ext.isNotEmpty && ext.length <= 4) return ext;
  return switch (mime) {
    'audio/mpeg' => 'MP3',
    'audio/flac' => 'FLAC',
    'audio/x-wav' || 'audio/wav' => 'WAV',
    'audio/mp4' || 'audio/aac' => 'AAC',
    'audio/ogg' => 'OGG',
    'audio/opus' => 'OPUS',
    _ => mime ?? 'Unknown',
  };
}

/// Track info and listening stats for one song.
class _SongDetails extends ConsumerWidget {
  const _SongDetails({required this.song});
  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(collectionsProvider);
    final tt = Theme.of(context).textTheme;
    final plays = c.playCounts[song.id] ?? 0;
    final last = c.lastPlayed[song.id];
    final rows = <(String, String)>[
      ('Artist', song.artist),
      ('Album', song.album),
      if (song.genre.isNotEmpty) ('Genre', song.genre),
      if (song.year > 0) ('Year', '${song.year}'),
      ('Length', formatDuration(song.duration)),
      ('Format', formatName(song.mimeType, song.path)),
      ('Plays', plays == 0 ? 'Not played yet' : plural(plays, 'play')),
      if (plays > 0) ('Time listened', 'About ${formatLongDuration(song.duration * plays)}'),
      if (last != null) ('Last played', formatDate(last)),
      ('Added', formatDate(song.dateAddedMs)),
      ('Bookmarks', '${c.bookmarksFor(song.id).length}'),
      ('Folder', LibraryIndex.folderDetail(LibraryIndex.folderOf(song))),
    ];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(song.title, style: tt.headlineSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 18),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 120, child: Text(label, style: tt.bodyMedium)),
                    Expanded(child: Text(value, style: tt.titleSmall)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
