import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../library_actions.dart';
import '../routes.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';
import 'songs.dart';

class ArtistsScreen extends ConsumerWidget {
  const ArtistsScreen({super.key, required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artists = ref.watch(libraryIndexProvider).artists;
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final tt = Theme.of(context).textTheme;
    return CustomScrollView(
      controller: controller,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: TabTitle(
            title: 'Artists',
            subtitle: artists.isEmpty ? 'The people behind your soundtrack' : plural(artists.length, 'artist'),
          ),
        ),
        if (artists.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.person_rounded,
              title: 'Find your familiar voices.',
              message: 'Your artists appear here when you add music.',
              actions: [
                FilledButton(onPressed: () => requestAccessAndScan(context, ref), child: const Text('Scan my music')),
              ],
            ),
          )
        else
          SliverFixedExtentList(
            itemExtent: math.max(88.0, titleSubtitleHeight(context) + 4 + 24),
            delegate: SliverChildBuilderDelegate((context, i) {
              final a = artists[i];
              return Pressable(
                onTap: () => openArtist(context, a),
                scale: 0.985,
                semanticLabel: a.name,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter - 4),
                  child: Row(
                    children: [
                      Artwork(song: a.cover, size: 64, radius: 32, iconScale: 0.36),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              '${plural(a.albums.length, 'album')}  ·  ${plural(a.songs.length, 'song')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: BigaColors.textFaint),
                    ],
                  ),
                ),
              );
            }, childCount: artists.length),
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
        ),
      ],
    );
  }
}
