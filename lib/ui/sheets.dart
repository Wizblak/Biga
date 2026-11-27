import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/lyrics_service.dart';
import '../domain/library_index.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'routes.dart';
import 'widgets/artwork.dart';
import 'widgets/common.dart';
import 'widgets/pressable.dart';
import 'screens/bookmarks_sheet.dart';
import 'screens/song_details_sheet.dart';

class SheetAction extends StatelessWidget {
  const SheetAction({super.key, required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 24, color: color ?? BigaColors.text),
            const SizedBox(width: 20),
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyLarge!.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<T?> showBigaSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.86),
      child: builder(ctx),
    ),
  );
}

Future<void> showSongOptions(BuildContext context, Song song) {
  return showBigaSheet(context, (ctx) => _SongOptions(song: song, hostContext: context));
}

class _SongOptions extends ConsumerWidget {
  const _SongOptions({required this.song, required this.hostContext});
  final Song song;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final fav = ref.watch(collectionsProvider.select((c) => c.isFavorite(song.id)));
    final handler = ref.read(audioHandlerProvider);
    final index = ref.read(libraryIndexProvider);
    void close() => Navigator.of(context).pop();

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
              child: Row(
                children: [
                  Artwork(song: song, size: 64, radius: 16, iconScale: 0.4),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(song.title, style: tt.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(
                          '${song.artist}  ·  ${song.album}',
                          style: tt.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SheetAction(
              icon: Icons.playlist_play_rounded,
              label: 'Play next',
              onTap: () {
                close();
                handler.playNext([song]);
                showBigaSnack(hostContext, 'Playing next');
              },
            ),
            SheetAction(
              icon: Icons.queue_music_rounded,
              label: 'Add to queue',
              onTap: () {
                close();
                handler.addToQueue([song]);
                showBigaSnack(hostContext, 'Added to queue');
              },
            ),
            SheetAction(
              icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              label: fav ? 'Remove from favorites' : 'Add to favorites',
              onTap: () {
                ref.read(collectionsProvider.notifier).toggleFavorite(song.id);
                close();
              },
            ),
            SheetAction(
              icon: Icons.playlist_add_rounded,
              label: 'Add to a playlist',
              onTap: () {
                close();
                showAddToPlaylist(hostContext, [song]);
              },
            ),
            if (index.albumsById[LibraryIndex.albumKeyOf(song)] != null)
              SheetAction(
                icon: Icons.album_rounded,
                label: 'Go to album',
                onTap: () {
                  close();
                  openAlbum(hostContext, index.albumsById[LibraryIndex.albumKeyOf(song)]!);
                },
              ),
            if (song.hasKnownArtist && index.artistsByName[song.artist] != null)
              SheetAction(
                icon: Icons.person_rounded,
                label: 'Go to artist',
                onTap: () {
                  close();
                  openArtist(hostContext, index.artistsByName[song.artist]!);
                },
              ),
            SheetAction(
              icon: Icons.bookmarks_rounded,
              label: 'Bookmarks',
              onTap: () {
                close();
                showBookmarks(hostContext, song);
              },
            ),
            SheetAction(
              icon: Icons.info_outline_rounded,
              label: 'Song details',
              onTap: () {
                close();
                showSongDetails(hostContext, song);
              },
            ),
            SheetAction(
              icon: Icons.format_quote_rounded,
              label: 'Import lyrics',
              onTap: () {
                close();
                importLyricsFor(hostContext, ref, song);
              },
            ),
            SheetAction(
              icon: Icons.remove_circle_outline_rounded,
              label: 'Remove from Biga',
              color: BigaColors.danger,
              onTap: () async {
                close();
                final ok = await confirmDialog(
                  hostContext,
                  title: 'Remove from Biga?',
                  message: song.source == SongSource.imported
                      ? 'Biga will delete its copy of this imported file.'
                      : 'The song stays on your phone. You can bring it back from Settings.',
                  confirm: 'Remove',
                );
                if (ok) await ref.read(libraryProvider.notifier).remove([song]);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

Future<void> importLyricsFor(BuildContext context, WidgetRef ref, Song song) async {
  final files = await FilePicker.pickFiles(type: FileType.any);
  if (files.isEmpty || !context.mounted) return;
  final f = files.first;
  if (!f.name.toLowerCase().endsWith('.lrc') && !f.name.toLowerCase().endsWith('.txt')) {
    showBigaSnack(context, 'Choose an .lrc lyrics file.');
    return;
  }
  try {
    final tmp = File('${Directory.systemTemp.path}/import.lrc');
    final length = await f.length() ?? 0;
    if (length > LyricsService.maxLrcBytes) {
      throw const LyricsImportException('Choose an LRC file smaller than 2 MB.');
    }
    await tmp.writeAsBytes(await f.readAsBytes());
    await ref.read(lyricsServiceProvider).importLrc(song.id, tmp);
    ref.invalidate(lyricsForSongProvider(song));
    if (context.mounted) showBigaSnack(context, 'Lyrics added. Every word in time.');
  } on LyricsImportException catch (e) {
    if (context.mounted) showBigaSnack(context, e.message);
  } catch (_) {
    if (context.mounted) showBigaSnack(context, 'The lyrics could not be imported.');
  }
}

/// Cached lyrics lookup used by the lyrics view.
final lyricsForSongProvider = FutureProvider.family<LyricsResult, Song>((ref, song) {
  final auto = ref.watch(settingsProvider.select((s) => s.autoLyrics));
  return ref.read(lyricsServiceProvider).lookup(song, allowNetwork: auto);
});

Future<void> showAddToPlaylist(BuildContext context, List<Song> songs) {
  return showBigaSheet(
    context,
    (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final playlists = ref.watch(collectionsProvider.select((c) => c.playlists));
        final tt = Theme.of(ctx).textTheme;
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
                child: Text('Add to playlist', style: tt.headlineSmall),
              ),
              SheetAction(
                icon: Icons.add_rounded,
                label: 'Create a playlist',
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final name = await promptText(context, title: 'Name your mix', hint: 'Late-night drive');
                  if (name == null || name.trim().isEmpty) return;
                  ref.read(collectionsProvider.notifier).createPlaylist(name, songIds: [for (final s in songs) s.id]);
                  if (context.mounted) showBigaSnack(context, 'Added to $name');
                },
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in playlists)
                      SheetAction(
                        icon: Icons.queue_music_rounded,
                        label: p.name,
                        onTap: () {
                          ref.read(collectionsProvider.notifier).addToPlaylist(p.id, [for (final s in songs) s.id]);
                          Navigator.of(ctx).pop();
                          showBigaSnack(context, 'Added to ${p.name}');
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    ),
  );
}

Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initial,
  String hint = '',
  String action = 'Save',
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint, counterText: ''),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.of(ctx).pop(controller.text), child: Text(action)),
      ],
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(foregroundColor: BigaColors.danger),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok == true;
}
