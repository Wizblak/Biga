import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../domain/library_index.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../library_actions.dart';
import '../routes.dart';
import '../sheets.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final index = lib.index;
    final filter = ref.watch(homeFilterProvider);
    final c = ref.watch(collectionsProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));

    final recent = index.resolve(c.recentlyPlayedIds(limit: 20));
    final mostPlayed = index.resolve(c.mostPlayedIds(limit: 20));
    final favorites = index.resolve(c.favorites);
    final added = index.isEmpty ? const <Song>[] : index.sorted(SongSort.recentlyAdded).take(20).toList();

    final sections = <Widget>[];
    Song? hero;
    String eyebrow = 'Recently played';
    switch (filter) {
      case HomeFilter.forYou:
        hero = recent.isNotEmpty ? recent.first : (added.isNotEmpty ? added.first : null);
        if (recent.isEmpty) eyebrow = 'Fresh in your library';
        if (recent.length > 1) {
          sections.add(_CardRow(title: 'Continue listening', songs: recent.skip(1).toList(), allSongs: recent));
        }
        if (mostPlayed.isNotEmpty) {
          sections.add(_CardRow(title: 'On repeat', songs: mostPlayed, allSongs: mostPlayed));
        }
        if (favorites.isNotEmpty) {
          sections.add(
            _CardRow(
              title: 'Your favorites',
              songs: favorites,
              allSongs: favorites,
              onViewAll: () => openFavorites(context),
            ),
          );
        }
        if (added.isNotEmpty) {
          sections.add(_CardRow(title: 'Recently added', songs: added, allSongs: added));
        }
      case HomeFilter.favorites:
        hero = favorites.isNotEmpty ? favorites.first : null;
        eyebrow = 'Your favorites';
        if (favorites.length > 1) {
          sections.add(
            _CardRow(
              title: 'Loved tracks',
              songs: favorites.skip(1).toList(),
              allSongs: favorites,
              onViewAll: () => openFavorites(context),
            ),
          );
        }
        final lovedArtists = {
          for (final s in favorites)
            if (s.hasKnownArtist) s.artist,
        }.take(12);
        if (lovedArtists.isNotEmpty) {
          sections.add(_ArtistRow(names: lovedArtists.toList()));
        }
      case HomeFilter.onDevice:
        hero = added.isNotEmpty ? added.first : null;
        eyebrow = 'Fresh in your library';
        if (added.length > 1) {
          sections.add(_CardRow(title: 'Recently added', songs: added.skip(1).toList(), allSongs: added));
        }
        if (index.albums.isNotEmpty) sections.add(const _AlbumRow());
        final artists = [
          for (final a in index.artists)
            if (a.name != Song.unknownArtist) a.name,
        ].take(12).toList();
        if (artists.isNotEmpty) sections.add(_ArtistRow(names: artists));
    }

    final empty = index.isEmpty;

    return CustomScrollView(
      controller: controller,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        const SliverToBoxAdapter(child: _Header()),
        if (empty)
          SliverFillRemaining(hasScrollBody: false, child: _Welcome(scanning: lib.status == ScanStatus.scanning))
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 8, 0, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (f, label) in [
                      (HomeFilter.forYou, 'For you'),
                      (HomeFilter.favorites, 'Favorites'),
                      (HomeFilter.onDevice, 'On device'),
                    ]) ...[
                      PillChip(
                        label: label,
                        selected: filter == f,
                        onTap: () => ref.read(homeFilterProvider.notifier).set(f),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: Motion.d(context, 380),
              switchInCurve: BigaCurves.emphasized,
              child: KeyedSubtree(
                key: ValueKey(filter),
                child: hero == null
                    ? const Padding(
                        padding: EdgeInsets.only(top: 24),
                        child: EmptyState(
                          icon: Icons.favorite_border_rounded,
                          title: 'A place for your favorites.',
                          message: 'Tap a heart while listening to save the songs that stay with you.',
                        ),
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 40, BigaSpace.gutter, 0),
                            child: EntranceFade(
                              child: HeroCard(
                                song: hero,
                                eyebrow: eyebrow,
                                queue: _heroQueue(hero, recent, added, favorites, filter),
                              ),
                            ),
                          ),
                          for (var i = 0; i < sections.length; i++) EntranceFade(index: i + 1, child: sections[i]),
                        ],
                      ),
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
        ),
      ],
    );
  }

  List<Song> _heroQueue(Song hero, List<Song> recent, List<Song> added, List<Song> favs, HomeFilter f) {
    final base = switch (f) {
      HomeFilter.forYou => recent.isNotEmpty ? recent : added,
      HomeFilter.favorites => favs,
      HomeFilter.onDevice => added,
    };
    return [hero, ...base.where((s) => s.id != hero.id)];
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  static const _lines = ['Stay a little.', 'Let the music speak.', 'Less noise. More music.'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();
    final line = _lines[now.day % _lines.length];
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 40, 12, 28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Biga', style: tt.displaySmall),
                  const SizedBox(height: 10),
                  Text(
                    '${greetingFor(now)}. $line',
                    style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted, fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  BigaIconButton(
                    icon: Icons.search_rounded,
                    tooltip: 'Search music',
                    size: 30,
                    onPressed: () => openSearch(context),
                  ),
                  BigaIconButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Settings',
                    size: 30,
                    onPressed: () => openSettings(context),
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

/// The large "Back to your rhythm." card: blurred artwork, warm gradient,
/// big headline and a cream play button.
class HeroCard extends ConsumerWidget {
  const HeroCard({super.key, required this.song, required this.eyebrow, required this.queue});
  final Song song;
  final String eyebrow;
  final List<Song> queue;

  static const _headlines = [
    'Back to\nyour rhythm.',
    'Pick up where\nyou left off.',
    'Let the music\nspeak.',
    'Your next favorite\nstarts here.',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final headline = _headlines[song.id.hashCode.abs() % _headlines.length];
    final handler = ref.read(audioHandlerProvider);
    return Pressable(
      onTap: () => openSongList(context, eyebrow, queue),
      scale: 0.98,
      semanticLabel: '$eyebrow: ${song.title}',
      child: Center(
        child: ConstrainedBox(
          // Keep the hero card a sensible size on tablets and in landscape.
          constraints: const BoxConstraints(maxWidth: 520),
          child: AspectRatio(
            aspectRatio: 1.12,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(BigaRadii.art),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(BigaRadii.art),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.decal),
                      child: Transform.scale(scale: 1.25, child: Artwork(song: song, radius: 0, iconScale: 0.12)),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x22000000), Color(0x55000000), Color(0xE00C0C0E)],
                          stops: [0, 0.45, 1],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 30, 22, 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Eyebrow(eyebrow, dot: true, color: kOnImage.withValues(alpha: 0.82))),
                              Icon(Icons.north_east_rounded, color: kOnImage.withValues(alpha: 0.82), size: 28),
                            ],
                          ),
                          // The headline shrinks to fit instead of pushing the play button out.
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.bottomLeft,
                                child: Text(headline, style: tt.displayMedium!.copyWith(height: 1.08, color: kOnImage)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.bodyLarge!.copyWith(color: kOnImage.withValues(alpha: 0.78)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Pressable(
                                onTap: () => handler.playSongs(queue),
                                scale: 0.9,
                                semanticLabel: 'Play ${song.title}',
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: BigaColors.playButton,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 8)),
                                    ],
                                  ),
                                  child: Icon(Icons.play_arrow_rounded, size: 38, color: BigaColors.onPlayButton),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardRow extends ConsumerWidget {
  const _CardRow({required this.title, required this.songs, required this.allSongs, this.onViewAll});
  final String title;
  final List<Song> songs;
  final List<Song> allSongs;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final tt = Theme.of(context).textTheme;
    const w = 196.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title, onViewAll: onViewAll ?? () => openSongList(context, title, allSongs)),
        SizedBox(
          height: w + 14 + 4 + titleSubtitleHeight(context) + 4,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
            itemCount: songs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (context, i) {
              final s = songs[i];
              return Pressable(
                onTap: () => handler.playSongs(songs, index: i),
                onLongPress: () => showSongOptions(context, s),
                semanticLabel: '${s.title} by ${s.artist}',
                child: SizedBox(
                  width: w,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(BigaRadii.card),
                          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 10))],
                        ),
                        child: Artwork(song: s, size: w, radius: BigaRadii.card),
                      ),
                      const SizedBox(height: 14),
                      Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
                      const SizedBox(height: 4),
                      Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AlbumRow extends ConsumerWidget {
  const _AlbumRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(libraryIndexProvider).albums.take(16).toList();
    final tt = Theme.of(context).textTheme;
    const w = 196.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'A home for every album', onViewAll: () => ref.read(tabIndexProvider.notifier).set(2)),
        SizedBox(
          height: w + 14 + 4 + titleSubtitleHeight(context) + 4,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
            itemCount: albums.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (context, i) {
              final a = albums[i];
              return Pressable(
                onTap: () => openAlbum(context, a),
                semanticLabel: a.title,
                child: SizedBox(
                  width: w,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Artwork(song: a.cover, size: w, radius: BigaRadii.card),
                      const SizedBox(height: 14),
                      Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
                      const SizedBox(height: 4),
                      Text(a.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ArtistRow extends ConsumerWidget {
  const _ArtistRow({required this.names});
  final List<String> names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(libraryIndexProvider);
    final tt = Theme.of(context).textTheme;
    final artists = [
      for (final n in names)
        if (index.artistsByName[n] != null) index.artistsByName[n]!,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Your familiar voices', onViewAll: () => ref.read(tabIndexProvider.notifier).set(3)),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
            itemCount: artists.length,
            separatorBuilder: (_, _) => const SizedBox(width: 18),
            itemBuilder: (context, i) {
              final a = artists[i];
              return Pressable(
                onTap: () => openArtist(context, a),
                semanticLabel: a.name,
                child: SizedBox(
                  width: 104,
                  child: Column(
                    children: [
                      Artwork(song: a.cover, size: 104, radius: 52, iconScale: 0.3),
                      const SizedBox(height: 12),
                      Text(
                        a.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Welcome extends ConsumerWidget {
  const _Welcome({required this.scanning});
  final bool scanning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        BigaSpace.gutter,
        24,
        BigaSpace.gutter,
        shellBottomPadding(context, hasSong: hasSong) * 0.2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(BigaRadii.art),
            child: AspectRatio(
              aspectRatio: 1.15,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('assets/images/afterglow.jpg', fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0xCC0C0C0E)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Eyebrow('Welcome to Biga', dot: true, color: kOnImage.withValues(alpha: 0.85)),
                        const Spacer(),
                        Text('Bring your\nmusic home.', style: tt.displaySmall!.copyWith(color: kOnImage)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Biga keeps every note on your device. No account. No ads.',
            style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted, height: 1.5),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: scanning ? null : () => requestAccessAndScan(context, ref),
              icon: scanning
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : const Icon(Icons.graphic_eq_rounded),
              label: Text(scanning ? 'Updating your music...' : 'Find my music'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton(onPressed: () => importAudioFiles(context, ref), child: const Text('Import audio files')),
          ),
        ],
      ),
    );
  }
}
