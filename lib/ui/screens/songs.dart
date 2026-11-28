import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/library_index.dart';
import '../../state/providers.dart';
import '../library_actions.dart';
import '../routes.dart';
import '../sheets.dart';
import '../shell.dart';
import '../../domain/models.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';
import 'group_list_page.dart';

/// Large title used by every tab, matching Home's "Biga" header.
class TabTitle extends StatelessWidget {
  const TabTitle({super.key, required this.title, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 24, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.displaySmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: tt.bodyMedium!.copyWith(color: BigaColors.textMuted)),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.zero,
              child: Row(
                children: [
                  ...actions,
                  BigaIconButton(
                    icon: Icons.search_rounded,
                    tooltip: 'Search music',
                    size: 24,
                    onPressed: () => openSearch(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String sortLabel(SongSort s) => switch (s) {
  SongSort.title => 'Title',
  SongSort.artist => 'Artist',
  SongSort.album => 'Album',
  SongSort.recentlyAdded => 'Recently added',
  SongSort.duration => 'Longest first',
};

class SongsScreen extends ConsumerWidget {
  const SongsScreen({super.key, required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(sortedSongsProvider);
    final sort = ref.watch(songSortProvider);
    final handler = ref.read(audioHandlerProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final tt = Theme.of(context).textTheme;

    return Scrollbar(
      controller: controller,
      interactive: true,
      thickness: 4,
      radius: const Radius.circular(4),
      child: CustomScrollView(
        controller: controller,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(child: TabTitle(title: 'Songs')),
          if (songs.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                title: 'Make room for your music.',
                message: 'Scan your phone for audio files, or import a few songs.',
                actions: [
                  FilledButton(onPressed: () => requestAccessAndScan(context, ref), child: const Text('Scan my music')),
                  TextButton(onPressed: () => importAudioFiles(context, ref), child: const Text('Import audio files')),
                ],
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: _SongsToolbar(songs: songs, onSort: () => _pickSort(context, ref, sort)),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 18, BigaSpace.gutter, 0),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    PillChip(label: 'Genres', selected: false, onTap: () => openGroups(context, GroupKind.genres)),
                    PillChip(label: 'Folders', selected: false, onTap: () => openGroups(context, GroupKind.folders)),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 22, BigaSpace.gutter, 6),
                child: Text('Sorted by ${sortLabel(sort).toLowerCase()}', style: tt.bodySmall),
              ),
            ),
            SliverFixedExtentList(
              itemExtent: songTileHeight(context),
              delegate: SliverChildBuilderDelegate(
                (context, i) => SongTile(
                  song: songs[i],
                  onTap: () => handler.playSongs(songs, index: i),
                ),
                childCount: songs.length,
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
          ),
        ],
      ),
    );
  }

  void _pickSort(BuildContext context, WidgetRef ref, SongSort current) {
    showBigaSheet(context, (ctx) {
      final accent = ref.read(accentProvider);
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 8),
              child: Text('Sort songs', style: Theme.of(ctx).textTheme.headlineSmall),
            ),
            for (final s in SongSort.values)
              SheetAction(
                icon: s == current ? Icons.check_rounded : Icons.circle_outlined,
                color: s == current ? accent : null,
                label: sortLabel(s),
                onTap: () {
                  ref.read(songSortProvider.notifier).set(s);
                  Navigator.of(ctx).pop();
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      );
    });
  }
}

/// One slim row: play all, shuffle, the song count and sort.
class _SongsToolbar extends ConsumerWidget {
  const _SongsToolbar({required this.songs, required this.onSort});
  final List<Song> songs;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BigaSpace.gutter - 12, 0, BigaSpace.gutter - 12, 0),
      child: Row(
        children: [
          BigaIconButton(
            icon: Icons.play_circle_outline_rounded,
            tooltip: 'Play all',
            size: 26,
            onPressed: () => handler.playSongs(songs),
          ),
          BigaIconButton(
            icon: Icons.shuffle_rounded,
            tooltip: 'Shuffle all',
            size: 24,
            onPressed: () => handler.playSongs(songs, shuffle: true),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              plural(songs.length, 'song'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodyMedium!.copyWith(color: BigaColors.textMuted),
            ),
          ),
          BigaIconButton(icon: Icons.swap_vert_rounded, tooltip: 'Sort songs', size: 24, onPressed: onSort),
        ],
      ),
    );
  }
}
