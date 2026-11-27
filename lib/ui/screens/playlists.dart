import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../routes.dart';
import '../sheets.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import 'songs.dart';

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key, required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(collectionsProvider);
    final index = ref.watch(libraryIndexProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final favorites = index.resolve(c.favorites);

    return CustomScrollView(
      controller: controller,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: TabTitle(
            title: 'Playlists',
            subtitle: 'Every mood deserves a mix.',
            actions: [
              BigaIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Create playlist',
                size: 30,
                onPressed: () => createPlaylistFlow(context, ref),
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: _PlaylistRow(
            title: 'Favorites',
            subtitle: favorites.isEmpty ? 'Tap a heart. Build your soundtrack.' : plural(favorites.length, 'song'),
            cover: favorites.isEmpty ? null : favorites.first,
            icon: Icons.favorite_rounded,
            onTap: () => openFavorites(context),
          ),
        ),
        if (c.playlists.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: EmptyState(
                icon: Icons.queue_music_rounded,
                title: 'Create a playlist',
                message: 'A late-night drive. A little focus. A slow Sunday. Start with a name, then add your songs.',
                actions: [
                  FilledButton(onPressed: () => createPlaylistFlow(context, ref), child: const Text('Create playlist')),
                ],
              ),
            ),
          )
        else
          SliverList.builder(
            itemCount: c.playlists.length,
            itemBuilder: (context, i) {
              final p = c.playlists[i];
              final songs = index.resolve(p.songIds);
              return _PlaylistRow(
                title: p.name,
                subtitle: songs.isEmpty ? 'Your playlist' : plural(songs.length, 'song'),
                cover: songs.isEmpty ? null : songs.first,
                icon: Icons.queue_music_rounded,
                onTap: () => openPlaylist(context, p.id),
              );
            },
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
        ),
      ],
    );
  }
}

Future<void> createPlaylistFlow(BuildContext context, WidgetRef ref) async {
  final name = await promptText(context, title: 'Name your mix', hint: 'Late-night drive', action: 'Create');
  if (name == null || name.trim().isEmpty) return;
  final p = ref.read(collectionsProvider.notifier).createPlaylist(name);
  if (context.mounted) openPlaylist(context, p.id);
}

class _PlaylistRow extends ConsumerWidget {
  const _PlaylistRow({
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.icon,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final Song? cover;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final accent = ref.watch(accentProvider);
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter - 4, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: cover != null
                  ? Artwork(song: cover, size: 72, radius: 20, iconScale: 0.36)
                  : Container(
                      decoration: BoxDecoration(
                        color: accentTint(accent, Theme.of(context).scaffoldBackgroundColor),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(icon, color: accent, size: 30),
                    ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleLarge),
                  const SizedBox(height: 4),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: BigaColors.textFaint),
          ],
        ),
      ),
    );
  }
}
