import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../routes.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';

enum GroupKind { genres, folders }

/// Lists genres or folders; each opens its songs.
class GroupListPage extends ConsumerWidget {
  const GroupListPage({super.key, required this.kind});
  final GroupKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(libraryIndexProvider);
    final groups = kind == GroupKind.genres ? index.genres : index.folders;
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    final title = kind == GroupKind.genres ? 'Genres' : 'Folders';
    final noun = kind == GroupKind.genres ? 'genre' : 'folder';

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: BigaBackBar()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 8, BigaSpace.gutter, 6),
              child: Text(title, style: tt.displaySmall),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 0, BigaSpace.gutter, 20),
              child: Text(plural(groups.length, noun), style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted)),
            ),
          ),
          if (groups.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: kind == GroupKind.genres ? Icons.style_rounded : Icons.folder_rounded,
                title: kind == GroupKind.genres ? 'No genres yet.' : 'No folders yet.',
                message: 'Scan your music and they will appear here.',
              ),
            )
          else
            SliverFixedExtentList(
              itemExtent: 84,
              delegate: SliverChildBuilderDelegate((context, i) {
                final g = groups[i];
                return _GroupTile(group: g, kind: kind, accent: accent);
              }, childCount: groups.length),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
          ),
        ],
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({required this.group, required this.kind, required this.accent});
  final SongGroup group;
  final GroupKind kind;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final detail = [if (group.detail.isNotEmpty) group.detail, plural(group.songs.length, 'song')].join('  ·  ');
    return Pressable(
      onTap: () => openSongList(context, group.name, group.songs),
      scale: 0.985,
      semanticLabel: group.name,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter - 4),
        child: Row(
          children: [
            if (kind == GroupKind.genres)
              Artwork(song: group.songs.first, size: 60, radius: 16, iconScale: 0.4)
            else
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(color: accentTint(accent, bg), borderRadius: BorderRadius.circular(16)),
                child: Icon(Icons.folder_rounded, color: accent, size: 28),
              ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
                  const SizedBox(height: 4),
                  Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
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
