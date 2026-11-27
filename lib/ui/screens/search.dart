import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/search.dart' as s;
import '../../state/providers.dart';
import '../routes.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _query = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(libraryIndexProvider);
    final results = s.search(index, _query);
    final handler = ref.read(audioHandlerProvider);
    final hasSong = ref.watch(currentSongProvider.select((x) => x != null));
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, BigaSpace.gutter, 8),
              child: Row(
                children: [
                  BigaIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: _onChanged,
                      textInputAction: TextInputAction.search,
                      style: tt.bodyLarge,
                      decoration: InputDecoration(
                        hintText: 'Songs, artists, albums',
                        prefixIcon: Icon(Icons.search_rounded, color: BigaColors.textMuted),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _controller.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _query.trim().isEmpty
                  ? const EmptyState(
                      icon: Icons.search_rounded,
                      title: 'Find your sound',
                      message: 'Search the music you have made your own.',
                    )
                  : results.isEmpty
                  ? const EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Nothing here yet',
                      message: 'Try a different title, artist, or album.',
                    )
                  : CustomScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        if (results.artists.isNotEmpty) ...[
                          const SliverToBoxAdapter(child: SectionHeader(title: 'Artists')),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 96 + 10 + textLineHeight(context, tt.titleSmall!) + 4,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
                                itemCount: results.artists.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 16),
                                itemBuilder: (context, i) {
                                  final a = results.artists[i];
                                  return Pressable(
                                    onTap: () => openArtist(context, a),
                                    semanticLabel: a.name,
                                    child: SizedBox(
                                      width: 96,
                                      child: Column(
                                        children: [
                                          Artwork(song: a.cover, size: 96, radius: 48, iconScale: 0.3),
                                          const SizedBox(height: 10),
                                          Text(
                                            a.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tt.titleSmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                        if (results.albums.isNotEmpty) ...[
                          const SliverToBoxAdapter(child: SectionHeader(title: 'Albums')),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height:
                                  136 +
                                  10 +
                                  textLineHeight(context, tt.titleSmall!) +
                                  textLineHeight(context, tt.bodySmall!) +
                                  4,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
                                itemCount: results.albums.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 16),
                                itemBuilder: (context, i) {
                                  final a = results.albums[i];
                                  return Pressable(
                                    onTap: () => openAlbum(context, a),
                                    semanticLabel: a.title,
                                    child: SizedBox(
                                      width: 136,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Artwork(song: a.cover, size: 136, radius: 22),
                                          const SizedBox(height: 10),
                                          Text(
                                            a.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tt.titleSmall,
                                          ),
                                          Text(
                                            a.artist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tt.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                        if (results.songs.isNotEmpty) ...[
                          const SliverToBoxAdapter(child: SectionHeader(title: 'Songs')),
                          SliverFixedExtentList(
                            itemExtent: songTileHeight(context),
                            delegate: SliverChildBuilderDelegate(
                              (context, i) => SongTile(
                                song: results.songs[i],
                                onTap: () => handler.playSongs(results.songs, index: i),
                              ),
                              childCount: results.songs.length,
                            ),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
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
