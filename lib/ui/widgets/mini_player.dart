import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../routes.dart';
import 'artwork.dart';
import 'play_icon.dart';
import 'pressable.dart';
import 'song_tile.dart';

const kMiniPlayerHeight = 92.0;

/// Floating frosted mini player. Tap or swipe up to open Now playing.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(currentSongProvider);
    final handler = ref.read(audioHandlerProvider);
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    final raised = Theme.of(context).colorScheme.surfaceContainerHigh;

    return AnimatedSwitcher(
      duration: Motion.d(context, 360),
      switchInCurve: BigaCurves.emphasized,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
          child: child,
        ),
      ),
      child: song == null
          ? const SizedBox.shrink(key: ValueKey('none'))
          : Padding(
              key: const ValueKey('mini'),
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: GestureDetector(
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < -250) openNowPlaying(context);
                },
                child: Pressable(
                  onTap: () => openNowPlaying(context),
                  scale: 0.98,
                  semanticLabel: 'Open now playing',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        height: miniPlayerHeight(context),
                        decoration: BoxDecoration(
                          color: raised.withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                        ),
                        child: Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 10, 16),
                              child: Row(
                                children: [
                                  Hero(
                                    tag: 'now-art',
                                    child: Artwork(song: song, size: 58, radius: 16, iconScale: 0.5),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: AnimatedSwitcher(
                                      duration: Motion.d(context, 300),
                                      child: Column(
                                        key: ValueKey(song.id),
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            song.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tt.titleMedium,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            song.artist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: tt.bodyMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Consumer(
                                    builder: (context, ref, _) {
                                      final playing = ref.watch(playingProvider).value ?? false;
                                      return Pressable(
                                        onTap: handler.togglePlay,
                                        scale: 0.85,
                                        semanticLabel: playing ? 'Pause' : 'Play',
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: PlayPauseIcon(playing: playing, size: 30, color: BigaColors.text),
                                        ),
                                      );
                                    },
                                  ),
                                  BigaIconButton(
                                    icon: Icons.skip_next_rounded,
                                    tooltip: 'Next track',
                                    size: 30,
                                    onPressed: handler.skipToNext,
                                  ),
                                ],
                              ),
                            ),
                            Positioned(left: 40, right: 40, bottom: 7, child: _MiniProgress(accent: accent)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _MiniProgress extends ConsumerWidget {
  const _MiniProgress({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? Duration.zero;
    final f = dur.inMilliseconds <= 0 ? 0.0 : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Stack(
        children: [
          Container(height: 3, color: BigaColors.track),
          FractionallySizedBox(
            widthFactor: f,
            child: Container(height: 3, color: accent.withValues(alpha: 0.75)),
          ),
        ],
      ),
    );
  }
}

/// The mini player is 86 tall, and grows when large fonts need the room.
double miniPlayerHeight(BuildContext context) {
  final needed = titleSubtitleHeight(context) + 4 + 28 + 8;
  return needed > 86 ? needed : 86;
}
