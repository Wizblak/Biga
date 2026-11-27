import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/biga_audio_handler.dart';
import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../routes.dart';
import '../sheets.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/play_icon.dart';

import 'package:flutter/rendering.dart';

import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';
import 'lyrics_view.dart';
import 'playback_sheet.dart';
import 'queue_sheet.dart';
import 'sleep_timer_sheet.dart';

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  bool _lyrics = false;
  double _topH = 56;
  double _controlsH = 300;

  void _report({double? top, double? controls}) {
    if ((top == null || (top - _topH).abs() < 0.5) && (controls == null || (controls - _controlsH).abs() < 0.5)) return;
    setState(() {
      _topH = top ?? _topH;
      _controlsH = controls ?? _controlsH;
    });
  }

  double _dragDy = 0;

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final song = ref.watch(currentSongProvider);
    if (song == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
      return const SizedBox.shrink();
    }
    final artColor = ref.watch(artworkColorProvider(song)).value;
    final glow = artColor ?? BigaColors.goldLight;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final dur = Motion.d(context, 700);

    return GestureDetector(
      // Swipe down anywhere outside the lyrics to close.
      onVerticalDragUpdate: _lyrics ? null : (d) => setState(() => _dragDy = math.max(0, _dragDy + d.delta.dy)),
      onVerticalDragEnd: _lyrics
          ? null
          : (d) {
              if (_dragDy > 140 || (d.primaryVelocity ?? 0) > 700) {
                _close();
              } else {
                setState(() => _dragDy = 0);
              }
            },
      child: AnimatedContainer(
        duration: _dragDy == 0 ? Motion.d(context, 260) : Duration.zero,
        curve: BigaCurves.spring,
        transform: Matrix4.translationValues(0, _dragDy * 0.6, 0),
        child: Material(
          color: bg,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(_dragDy > 0 ? 32 : 0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Ambient background: blurred art + a color wash that eases between songs.
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: dur,
                  child: Opacity(
                    key: ValueKey(song.albumId.isEmpty ? song.id : song.albumId),
                    opacity: 0.32,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60, tileMode: TileMode.decal),
                      child: Transform.scale(scale: 1.4, child: Artwork(song: song, radius: 0, iconScale: 0)),
                    ),
                  ),
                ),
              ),
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: glow),
                duration: dur,
                builder: (context, c, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.alphaBlend((c ?? glow).withValues(alpha: 0.42), bg),
                        Color.alphaBlend((c ?? glow).withValues(alpha: 0.12), bg),
                        bg,
                      ],
                      stops: const [0, 0.42, 0.78],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final top = _TopBar(song: song, lyrics: _lyrics, onClose: _close);
                    final stage = _Stage(
                      song: song,
                      lyrics: _lyrics,
                      onToggleLyrics: () => setState(() => _lyrics = !_lyrics),
                    );
                    final controls = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Seek(),
                        const SizedBox(height: 14),
                        const _Controls(),
                        const SizedBox(height: 22),
                        _BottomActions(lyrics: _lyrics, onLyrics: () => setState(() => _lyrics = !_lyrics)),
                        const SizedBox(height: 12),
                        const _Footer(),
                        const SizedBox(height: 8),
                      ],
                    );
                    // Landscape phones and tablets: artwork on the left, controls on the right.
                    if (c.maxWidth > c.maxHeight && c.maxWidth >= 560) {
                      return Column(
                        children: [
                          top,
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: stage),
                                Expanded(
                                  child: Center(
                                    child: SingleChildScrollView(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 560),
                                        child: controls,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }
                    // Portrait: like the original design, the artwork spans the width,
                    // and the whole player scrolls when the screen is too short.
                    const pad = BigaSpace.gutter + 8;
                    final fullArt = math.min(c.maxWidth - pad * 2, 520.0);
                    final minStage = fullArt + _Stage.titleBlockHeight(context) + 36;
                    final stageH = math.max(minStage, c.maxHeight - _topH - _controlsH);
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Column(
                        children: [
                          _SizeReporter(
                            onSize: (s) => _report(top: s.height),
                            child: top,
                          ),
                          SizedBox(height: stageH, child: stage),
                          _SizeReporter(
                            onSize: (s) => _report(controls: s.height),
                            child: controls,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.song, required this.lyrics, required this.onClose});
  final Song song;
  final bool lyrics;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          BigaIconButton(
            icon: Icons.keyboard_arrow_down_rounded,
            tooltip: 'Close player',
            size: 32,
            onPressed: onClose,
          ),
          Expanded(
            child: Column(
              children: [
                Eyebrow(lyrics ? 'Lyrics' : 'Now playing'),
                const SizedBox(height: 6),
                Text(song.album, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
              ],
            ),
          ),
          BigaIconButton(
            icon: Icons.more_horiz_rounded,
            tooltip: 'Track options',
            size: 30,
            onPressed: () => showSongOptions(context, song),
          ),
        ],
      ),
    );
  }
}

/// Artwork, title and (optionally) lyrics. When lyrics open, the artwork
/// glides up into a thumbnail beside the title and the lyrics rise beneath.
class _Stage extends ConsumerWidget {
  const _Stage({required this.song, required this.lyrics, required this.onToggleLyrics});
  final Song song;
  final bool lyrics;
  final VoidCallback onToggleLyrics;

  /// Room for a two-line title and the artist at the current font size.
  static double titleBlockHeight(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return textLineHeight(context, playerTitleStyle(tt)) * 2 +
        2 +
        math.max(48, textLineHeight(context, tt.titleMedium!)) +
        28;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final fav = ref.watch(collectionsProvider.select((c) => c.isFavorite(song.id)));
    final d = Motion.d(context, 560);
    const curve = BigaCurves.emphasized;
    return LayoutBuilder(
      builder: (context, c) {
        const pad = BigaSpace.gutter + 8;
        final titleBlock = titleBlockHeight(context);
        final big = math.max(120.0, math.min(c.maxWidth - pad * 2, c.maxHeight - titleBlock - 24));
        const small = 64.0;
        final artSize = lyrics ? small : big;
        final artLeft = lyrics ? pad : (c.maxWidth - big) / 2;
        final artTop = lyrics ? 12.0 : math.max(8.0, (c.maxHeight - big - titleBlock) / 2);
        final titleTop = lyrics ? 12.0 : artTop + big + 28;
        final titleLeft = lyrics ? pad + small + 16 : pad;

        return Stack(
          children: [
            AnimatedPositioned(
              duration: d,
              curve: curve,
              left: artLeft,
              top: artTop,
              width: artSize,
              height: artSize,
              child: GestureDetector(
                onTap: lyrics ? onToggleLyrics : null,
                child: Hero(
                  tag: 'now-art',
                  child: _FloatingArt(song: song, size: artSize, radius: lyrics ? 16 : BigaRadii.art, enabled: !lyrics),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: d,
              curve: curve,
              left: titleLeft,
              right: pad - 8,
              top: titleTop,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: Motion.d(context, 320),
                      child: Column(
                        key: ValueKey(song.id),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: d,
                            curve: curve,
                            style: lyrics ? tt.titleLarge! : playerTitleStyle(tt),
                            child: Text(song.title, maxLines: lyrics ? 1 : 2, overflow: TextOverflow.ellipsis),
                          ),
                          SizedBox(height: lyrics ? 0 : 2),
                          GestureDetector(
                            onTap: () {
                              final a = ref.read(libraryIndexProvider).artistsByName[song.artist];
                              if (a == null || !song.hasKnownArtist) return;
                              Navigator.of(context).pop();
                              final nav = shellNavigatorKey.currentState;
                              if (nav != null) openArtist(nav.context, a);
                            },
                            behavior: HitTestBehavior.opaque,
                            // A full 48dp tap area for opening the artist.
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                heightFactor: 1,
                                child: Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tt.titleMedium!.copyWith(
                                    color: BigaColors.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _Heart(active: fav, onTap: () => ref.read(collectionsProvider.notifier).toggleFavorite(song.id)),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: small + 36,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !lyrics,
                child: AnimatedOpacity(
                  duration: Motion.d(context, 420),
                  opacity: lyrics ? 1 : 0,
                  child: AnimatedSlide(
                    duration: d,
                    curve: curve,
                    offset: lyrics ? Offset.zero : const Offset(0, 0.08),
                    child: lyrics ? LyricsView(song: song) : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Artwork that floats gently, tilts with your finger, sinks a little when
/// paused, and swipes left/right to change track.
class _FloatingArt extends ConsumerStatefulWidget {
  const _FloatingArt({required this.song, required this.size, required this.radius, required this.enabled});
  final Song song;
  final double size;
  final double radius;
  final bool enabled;

  @override
  ConsumerState<_FloatingArt> createState() => _FloatingArtState();
}

class _FloatingArtState extends ConsumerState<_FloatingArt> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 6))
    ..repeat();
  Offset _tilt = Offset.zero;
  double _swipe = 0;

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(playingProvider).value ?? false;
    final amp = widget.enabled ? Motion.amplitudeOf(context) : 0.0;
    final handler = ref.read(audioHandlerProvider);
    return GestureDetector(
      onPanUpdate: widget.enabled
          ? (d) => setState(() {
              _tilt = Offset(
                (_tilt.dx + d.delta.dx / widget.size).clamp(-0.5, 0.5),
                (_tilt.dy + d.delta.dy / widget.size).clamp(-0.5, 0.5),
              );
              _swipe += d.delta.dx;
            })
          : null,
      onPanEnd: widget.enabled
          ? (d) {
              final v = d.velocity.pixelsPerSecond.dx;
              if (_swipe < -widget.size * 0.25 || v < -900) {
                Haptics.tap();
                handler.skipToNext();
              } else if (_swipe > widget.size * 0.25 || v > 900) {
                Haptics.tap();
                handler.skipToPrevious();
              }
              setState(() {
                _tilt = Offset.zero;
                _swipe = 0;
              });
            }
          : null,
      child: AnimatedBuilder(
        animation: _float,
        builder: (context, child) {
          final t = _float.value * 2 * math.pi;
          final dy = math.sin(t) * 6 * amp;
          final rx = (-_tilt.dy * 0.35 + math.cos(t) * 0.012 * amp);
          final ry = (_tilt.dx * 0.35 + math.sin(t) * 0.012 * amp);
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..translateByDouble(_swipe * 0.25, dy, 0, 1)
              ..rotateX(rx)
              ..rotateY(ry),
            child: child,
          );
        },
        child: AnimatedScale(
          scale: playing || !widget.enabled ? 1 : 0.97,
          duration: Motion.d(context, 600),
          curve: BigaCurves.spring,
          child: AnimatedContainer(
            duration: Motion.d(context, 500),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: playing ? 0.55 : 0.35),
                  blurRadius: playing ? 48 : 24,
                  offset: Offset(0, playing ? 26 : 12),
                ),
              ],
            ),
            child: AnimatedSwitcher(
              duration: Motion.d(context, 420),
              switchInCurve: BigaCurves.emphasized,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(anim), child: child),
              ),
              child: Artwork(
                key: ValueKey(widget.song.id),
                song: widget.song,
                size: widget.size,
                radius: widget.radius,
                iconScale: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final accent = ref.watch(accentProvider);
        return Pressable(
          onTap: onTap,
          scale: 0.8,
          haptic: false,
          semanticLabel: active ? 'Remove favorite' : 'Add favorite',
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: AnimatedSwitcher(
              duration: Motion.d(context, 360),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: CurvedAnimation(parent: anim, curve: BigaCurves.elastic),
                child: child,
              ),
              child: Icon(
                active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(active),
                color: active ? accent : BigaColors.text,
                size: 32,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Seek extends ConsumerStatefulWidget {
  const _Seek();

  @override
  ConsumerState<_Seek> createState() => _SeekState();
}

class _SeekState extends ConsumerState<_Seek> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final song = ref.watch(currentSongProvider);
    final dur = ref.watch(durationProvider).value ?? song?.duration ?? Duration.zero;
    final total = dur.inMilliseconds.toDouble();
    final value = _drag ?? (total <= 0 ? 0.0 : pos.inMilliseconds.clamp(0, total).toDouble());
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter + 2),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: _drag != null ? 5 : 3,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: _drag != null ? 9 : 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              padding: EdgeInsets.zero,
            ),
            child: SizedBox(
              height: 28,
              child: Slider(
                value: value.clamp(0, total <= 0 ? 1 : total),
                max: total <= 0 ? 1 : total,
                onChangeStart: total <= 0 ? null : (v) => setState(() => _drag = v),
                onChanged: total <= 0 ? null : (v) => setState(() => _drag = v),
                onChangeEnd: total <= 0
                    ? null
                    : (v) {
                        ref.read(audioHandlerProvider).seek(Duration(milliseconds: v.round()));
                        setState(() => _drag = null);
                      },
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // Times shrink rather than wrap when large fonts leave little room.
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatDuration(Duration(milliseconds: value.round())),
                      maxLines: 1,
                      style: tt.bodyMedium,
                    ),
                  ),
                ),
              ),
              BigaIconButton(
                icon: Icons.replay_10_rounded,
                tooltip: 'Back 10 seconds',
                size: 26,
                onPressed: () => ref.read(audioHandlerProvider).skipBy(const Duration(seconds: -10)),
              ),
              const SizedBox(width: 18),
              BigaIconButton(
                icon: Icons.forward_10_rounded,
                tooltip: 'Forward 10 seconds',
                size: 26,
                onPressed: () => ref.read(audioHandlerProvider).skipBy(const Duration(seconds: 10)),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatDuration(dur), maxLines: 1, style: tt.bodyMedium),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final playing = ref.watch(playingProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final repeat = ref.watch(repeatProvider).value ?? RepeatSetting.off;
    final accent = ref.watch(accentProvider);
    // Narrow phones get a slightly smaller play button so all five controls fit.
    final compact = MediaQuery.sizeOf(context).width < 370;
    final playSize = compact ? 76.0 : (MediaQuery.sizeOf(context).width >= 400 ? 100.0 : 92.0);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _Toggle(
            icon: Icons.shuffle_rounded,
            active: shuffle,
            accent: accent,
            tooltip: shuffle ? 'Disable shuffle' : 'Enable shuffle',
            onTap: handler.toggleShuffle,
          ),
          BigaIconButton(
            icon: Icons.skip_previous_rounded,
            tooltip: 'Previous track',
            size: compact ? 34 : 40,
            padding: compact ? 8 : 12,
            onPressed: handler.skipToPrevious,
          ),
          Pressable(
            onTap: handler.togglePlay,
            scale: 0.9,
            semanticLabel: playing ? 'Pause' : 'Play',
            child: AnimatedContainer(
              duration: Motion.d(context, 400),
              width: playSize,
              height: playSize,
              decoration: BoxDecoration(
                color: BigaColors.playButton,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: BigaColors.playButton.withValues(alpha: playing ? 0.22 : 0.1),
                    blurRadius: playing ? 36 : 18,
                    spreadRadius: playing ? 2 : 0,
                  ),
                ],
              ),
              child: Center(
                child: PlayPauseIcon(playing: playing, size: compact ? 38 : 44, color: BigaColors.onPlayButton),
              ),
            ),
          ),
          BigaIconButton(
            icon: Icons.skip_next_rounded,
            tooltip: 'Next track',
            size: compact ? 34 : 40,
            padding: compact ? 8 : 12,
            onPressed: handler.skipToNext,
          ),
          _Toggle(
            icon: repeat == RepeatSetting.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
            active: repeat != RepeatSetting.off,
            accent: accent,
            tooltip: switch (repeat) {
              RepeatSetting.off => 'Repeat all',
              RepeatSetting.all => 'Repeat one',
              RepeatSetting.one => 'Repeat off',
            },
            onTap: handler.cycleRepeat,
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.active,
    required this.accent,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final bool active;
  final Color accent;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onTap,
        scale: 0.85,
        semanticLabel: tooltip,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: Motion.d(context, 240),
                child: Icon(
                  icon,
                  key: ValueKey(icon),
                  size: 30,
                  color: active ? accent : BigaColors.text.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: Motion.d(context, 240),
                width: 4,
                height: 4,
                decoration: BoxDecoration(color: active ? accent : Colors.transparent, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomActions extends ConsumerWidget {
  const _BottomActions({required this.lyrics, required this.onLyrics});
  final bool lyrics;
  final VoidCallback onLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final sleeping = ref.watch(sleepTimerProvider.select((s) => s.active));
    final speed = ref.watch(settingsProvider.select((s) => s.speed));
    final speedChanged = (speed - 1).abs() > 0.01;
    final tt = Theme.of(context).textTheme;
    // Words beside the icons only when they fit; the icons keep their spoken labels.
    final width = MediaQuery.sizeOf(context).width;
    final roomy = width >= 520 || (width >= 350 && MediaQuery.textScalerOf(context).scale(16) <= 19);
    final showLabels = roomy;
    Widget action(IconData icon, String? label, bool active, VoidCallback onTap, String semantic) => Pressable(
      onTap: onTap,
      semanticLabel: semantic,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: active ? accent : BigaColors.text.withValues(alpha: 0.85)),
            if (label != null && (showLabels || label != semantic)) ...[
              const SizedBox(width: 12),
              Text(
                label,
                style: tt.titleMedium!.copyWith(
                  color: active ? accent : BigaColors.text.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.spaceEvenly,
      children: [
        action(Icons.format_quote_rounded, 'Lyrics', lyrics, onLyrics, 'Lyrics'),
        action(Icons.bedtime_outlined, null, sleeping, () => showSleepTimer(context), 'Sleep timer'),
        action(
          Icons.speed_rounded,
          speedChanged ? speedLabel(speed) : null,
          speedChanged,
          () => showPlaybackSheet(context),
          'Speed and volume',
        ),
        action(Icons.queue_music_rounded, 'Queue', false, () => showQueue(context), 'Queue'),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const WaveMark(size: 18, color: BigaColors.goldLight),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'ON THIS DEVICE',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

/// Reports its child's laid-out size after each layout that changes it.
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onSize, required super.child});
  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReporter renderObject) => renderObject.onSize = onSize;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onSize);
  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final s = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(s));
  }
}

/// The large song title on the player: big and a little lighter, as in 1.2.0.
TextStyle playerTitleStyle(TextTheme tt) => tt.displaySmall!.copyWith(
  fontSize: tt.displaySmall!.fontSize! * 0.92,
  fontWeight: FontWeight.w600,
  letterSpacing: -1.0,
  height: 1.1,
);
