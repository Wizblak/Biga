import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/pressable.dart';

void showBookmarks(BuildContext context, Song song) =>
    showBigaSheet(context, (ctx) => _BookmarksSheet(song: song, hostContext: context));

/// Saved spots in a track. Tap to jump there; swipe to delete.
class _BookmarksSheet extends ConsumerWidget {
  const _BookmarksSheet({required this.song, required this.hostContext});
  final Song song;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.watch(collectionsProvider.select((c) => c.bookmarksFor(song.id)));
    final isCurrent = ref.watch(currentSongProvider.select((s) => s?.id == song.id));
    final handler = ref.read(audioHandlerProvider);
    final notifier = ref.read(collectionsProvider.notifier);
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;

    Future<void> add() async {
      final at = handler.positionNow;
      final name = await promptText(
        context,
        title: 'Bookmark at ${formatDuration(at)}',
        initial: 'Bookmark at ${formatDuration(at)}',
      );
      if (name == null) return;
      notifier.addBookmark(song.id, at, name.trim().isEmpty ? 'Bookmark at ${formatDuration(at)}' : name.trim());
    }

    Future<void> jump(Bookmark b) async {
      Navigator.of(context).pop();
      if (!isCurrent) await handler.playSongs([song]);
      await handler.seek(b.position);
      await handler.play();
    }

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 20, 4),
            child: Text('Bookmarks', style: tt.headlineMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
            child: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
          ),
          if (isCurrent)
            SheetAction(icon: Icons.bookmark_add_rounded, label: 'Bookmark this moment', color: accent, onTap: add),
          if (marks.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 24),
              child: Text(
                isCurrent
                    ? 'Save a spot in a podcast, audiobook or long mix and come back to it any time.'
                    : 'Play this track to add bookmarks.',
                style: tt.bodyLarge,
              ),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final b in marks)
                    Dismissible(
                      key: ValueKey('bm-${b.createdMs}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 28),
                        color: BigaColors.danger.withValues(alpha: 0.16),
                        child: Icon(Icons.delete_outline_rounded, color: BigaColors.danger),
                      ),
                      onDismissed: (_) => notifier.removeBookmark(song.id, b.createdMs),
                      child: Pressable(
                        onTap: () => jump(b),
                        scale: 0.985,
                        semanticLabel: '${b.label}, ${formatDuration(b.position)}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                          child: Row(
                            children: [
                              Icon(Icons.bookmark_rounded, color: accent),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Text(
                                  b.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.titleMedium,
                                ),
                              ),
                              Text(formatDuration(b.position), style: tt.bodyMedium),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
