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
import '../widgets/play_icon.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../widgets/pressable.dart';
import 'equalizer_sheet.dart';
import 'lyrics_view.dart';
import 'playback_sheet.dart';
import 'queue_sheet.dart';
import 'sleep_timer_sheet.dart';

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  /// Whether the full player is on screen, so a notification tap doesn't open a second one.
  static bool get isOpen => _openCount > 0;
  static int _openCount = 0;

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

  @override
  void initState() {
    super.initState();
    NowPlayingScreen._openCount++;
  }

  @override
  void dispose() {
    NowPlayingScreen._openCount--;
    super.dispose();
  }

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
    // The player always sits on dark blurred art, in light mode too.
    const bg = Color(0xFF0C0C0E);
    final dur = Motion.d(context, 700);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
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
                // Blurred artwork fills the screen, under a soft dark veil that
                // keeps white text readable on any cover.
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: dur,
                    child: ImageFiltered(
                      key: ValueKey(song.albumId.isEmpty ? song.id : song.albumId),
                      imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50, tileMode: TileMode.clamp),
                      child: Transform.scale(scale: 1.3, child: Artwork(song: song, radius: 0, iconScale: 0)),
                    ),
                  ),
                ),
                const ColoredBox(color: Color(0x52000000)),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final top = _TopBar(song: song, onClose: _close);
                      final stage = _Stage(song: song, lyrics: _lyrics);
                      final controls = Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ActionRow(song: song),
                          const SizedBox(height: 8),
                          const _Seek(),
                          const SizedBox(height: 16),
                          const _Controls(),
                          const SizedBox(height: 16),
                          _BottomActions(lyrics: _lyrics, onLyrics: () => setState(() => _lyrics = !_lyrics)),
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
                      // Portrait: the artwork takes whatever the header and controls
                      // leave, so everything fits on one screen. Only very short screens
                      // or very large fonts make the player scroll.
                      final stageH = math.max(_Stage.minHeight, c.maxHeight - _topH - _controlsH);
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
      ),
    );
  }
}

/// White ink used across the player, which always sits on dark blurred art.
const _ink = kOnImage;
Color _inkAt(double opacity) => kOnImage.withValues(alpha: opacity);

/// Back on the left, equalizer on the right, the song title centered between
/// them on the same line, and the artist just below.
class _TopBar extends ConsumerWidget {
  const _TopBar({required this.song, required this.onClose});
  final Song song;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        children: [
          Row(
            children: [
              BigaIconButton(
                icon: Icons.keyboard_arrow_down_rounded,
                tooltip: 'Close player',
                size: 28,
                color: _ink,
                onPressed: onClose,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.d(context, 320),
                  child: Text(
                    song.title,
                    key: ValueKey(song.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: playerTitleStyle(tt),
                  ),
                ),
              ),
              BigaIconButton(
                icon: Icons.tune_rounded,
                tooltip: 'Equalizer',
                size: 26,
                color: _ink,
                onPressed: () => showEqualizer(context),
              ),
            ],
          ),
          // The artist opens their page; the tap area is a full 48dp tall.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final a = ref.read(libraryIndexProvider).artistsByName[song.artist];
              if (a == null || !song.hasKnownArtist) return;
              Navigator.of(context).pop();
              final nav = shellNavigatorKey.currentState;
              if (nav != null) openArtist(nav.context, a);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(48, 6, 48, 0),
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 1,
                  child: Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: playerArtistStyle(tt),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The artwork, or the lyrics in its place.
class _Stage extends StatelessWidget {
  const _Stage({required this.song, required this.lyrics});
  final Song song;
  final bool lyrics;

  static const minHeight = 200.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 24.0;
        final art = math.max(120.0, math.min(math.min(c.maxWidth - pad * 2, 560.0), c.maxHeight - 16));
        return AnimatedSwitcher(
          duration: Motion.d(context, 420),
          switchInCurve: BigaCurves.emphasized,
          child: lyrics
              ? PlayerInk(
                  key: const ValueKey('lyrics'),
                  child: LyricsView(song: song),
                )
              : Center(
                  key: const ValueKey('art'),
                  child: SizedBox(
                    width: art,
                    height: art,
                    child: Hero(
                      tag: 'now-art',
                      child: _FloatingArt(song: song, size: art, radius: BigaRadii.art, enabled: true),
                    ),
                  ),
                ),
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
                BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 8)),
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

/// Favorite, add to playlist, sleep timer and more, evenly spaced in one row.
class _ActionRow extends ConsumerWidget {
  const _ActionRow({required this.song});
  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final fav = ref.watch(collectionsProvider.select((c) => c.isFavorite(song.id)));
    final sleeping = ref.watch(sleepTimerProvider.select((s) => s.active));
    Widget action(IconData icon, String label, VoidCallback onTap, {bool active = false}) => Tooltip(
      message: label,
      child: Pressable(
        onTap: onTap,
        scale: 0.85,
        semanticLabel: label,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedSwitcher(
              duration: Motion.d(context, 300),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: CurvedAnimation(parent: anim, curve: BigaCurves.elastic),
                child: child,
              ),
              child: Icon(icon, key: ValueKey(icon), size: 26, color: active ? accent : _inkAt(0.9)),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          action(
            fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            fav ? 'Remove favorite' : 'Add favorite',
            () => ref.read(collectionsProvider.notifier).toggleFavorite(song.id),
            active: fav,
          ),
          action(Icons.add_box_outlined, 'Add to playlist', () => showAddToPlaylist(context, [song])),
          action(Icons.timer_outlined, 'Sleep timer', () => showSleepTimer(context), active: sleeping),
          action(Icons.more_vert_rounded, 'Track options', () => showSongOptions(context, song)),
        ],
      ),
    );
  }
}

/// Back 10s, the progress bar with its times, and forward 10s.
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
    final timeStyle = playerTimeStyle(Theme.of(context).textTheme);
    final handler = ref.read(audioHandlerProvider);
    Widget time(String text, Alignment a) => Expanded(
      child: Align(
        alignment: a,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: timeStyle),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nudged up so the ±10 buttons line up with the bar, not the times.
              Transform.translate(
                offset: const Offset(0, -8),
                child: BigaIconButton(
                  icon: Icons.replay_10_rounded,
                  tooltip: 'Back 10 seconds',
                  size: 24,
                  color: _inkAt(0.9),
                  onPressed: () => handler.skipBy(const Duration(seconds: -10)),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        activeTrackColor: _inkAt(0.95),
                        inactiveTrackColor: _inkAt(0.20),
                        thumbColor: _ink,
                        overlayColor: _inkAt(0.12),
                        trackShape: const RoundedRectSliderTrackShape(),
                        thumbShape: RoundSliderThumbShape(enabledThumbRadius: _drag != null ? 8 : 6, elevation: 0),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                        padding: EdgeInsets.zero,
                      ),
                      child: SizedBox(
                        height: 32,
                        child: Slider(
                          value: value.clamp(0, total <= 0 ? 1 : total),
                          max: total <= 0 ? 1 : total,
                          semanticFormatterCallback: (v) => formatDuration(Duration(milliseconds: v.round())),
                          onChangeStart: total <= 0 ? null : (v) => setState(() => _drag = v),
                          onChanged: total <= 0 ? null : (v) => setState(() => _drag = v),
                          onChangeEnd: total <= 0
                              ? null
                              : (v) {
                                  handler.seek(Duration(milliseconds: v.round()));
                                  setState(() => _drag = null);
                                },
                        ),
                      ),
                    ),
                    // Times line up with the two ends of the bar.
                    Row(
                      children: [
                        time(formatDuration(Duration(milliseconds: value.round())), Alignment.centerLeft),
                        time(formatDuration(dur), Alignment.centerRight),
                      ],
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -8),
                child: BigaIconButton(
                  icon: Icons.forward_10_rounded,
                  tooltip: 'Forward 10 seconds',
                  size: 24,
                  color: _inkAt(0.9),
                  onPressed: () => handler.skipBy(const Duration(seconds: 10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shuffle, previous, play, next and repeat, with play as the centerpiece.
class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final playing = ref.watch(playingProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final repeat = ref.watch(repeatProvider).value ?? RepeatSetting.off;
    final accent = ref.watch(accentProvider);
    // Narrow phones get a slightly smaller play button so every control keeps
    // a full 48dp touch area.
    final compact = MediaQuery.sizeOf(context).width < 360;
    final playSize = compact ? 76.0 : 84.0;
    final gap = compact ? 12.0 : 20.0; // + 8dp button padding = 28dp to the icon
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: _Toggle(
                icon: Icons.shuffle_rounded,
                active: shuffle,
                accent: accent,
                tooltip: shuffle ? 'Disable shuffle' : 'Enable shuffle',
                onTap: handler.toggleShuffle,
              ),
            ),
          ),
          BigaIconButton(
            icon: Icons.skip_previous_rounded,
            tooltip: 'Previous track',
            size: 32,
            padding: 8,
            color: _ink,
            onPressed: handler.skipToPrevious,
          ),
          SizedBox(width: gap),
          Pressable(
            onTap: handler.togglePlay,
            scale: 0.9,
            semanticLabel: playing ? 'Pause' : 'Play',
            child: Container(
              width: playSize,
              height: playSize,
              decoration: BoxDecoration(color: _inkAt(0.18), shape: BoxShape.circle),
              child: Center(
                child: PlayPauseIcon(playing: playing, size: 36, color: _ink),
              ),
            ),
          ),
          SizedBox(width: gap),
          BigaIconButton(
            icon: Icons.skip_next_rounded,
            tooltip: 'Next track',
            size: 32,
            padding: 8,
            color: _ink,
            onPressed: handler.skipToNext,
          ),
          Expanded(
            child: Center(
              child: _Toggle(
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
            ),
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
        child: SizedBox(
          width: 48,
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: Motion.d(context, 240),
                child: Icon(icon, key: ValueKey(icon), size: 26, color: active ? accent : _inkAt(0.9)),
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

/// Lyrics, speed and queue.
class _BottomActions extends ConsumerWidget {
  const _BottomActions({required this.lyrics, required this.onLyrics});
  final bool lyrics;
  final VoidCallback onLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final speed = ref.watch(settingsProvider.select((s) => s.speed));
    final speedChanged = (speed - 1).abs() > 0.01;
    final tt = Theme.of(context).textTheme;
    // Words beside the icons only when they fit; the icons keep their spoken labels.
    final roomy = MediaQuery.textScalerOf(context).scale(16) <= 19;
    Widget action(IconData icon, String? label, bool active, VoidCallback onTap, String semantic) => Pressable(
      onTap: onTap,
      semanticLabel: semantic,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: active ? accent : _inkAt(0.9)),
              if (label != null && (roomy || label != semantic)) ...[
                const SizedBox(width: 8),
                Text(
                  label,
                  style: tt.bodyMedium!.copyWith(
                    fontSize: 13 * (tt.bodyMedium!.fontSize! / 14),
                    fontWeight: FontWeight.w500,
                    color: active ? accent : _inkAt(0.9),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: [
          action(Icons.format_quote_rounded, 'Lyrics', lyrics, onLyrics, 'Lyrics'),
          action(
            Icons.speed_rounded,
            speedChanged ? speedLabel(speed) : 'Speed',
            speedChanged,
            () => showPlaybackSheet(context),
            'Speed and volume',
          ),
          action(Icons.queue_music_rounded, 'Queue', false, () => showQueue(context), 'Queue'),
        ],
      ),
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

/// Player song title: 24 / medium / 28 line height, in the phone's own sans.
TextStyle playerTitleStyle(TextTheme tt) {
  final base = tt.headlineSmall!;
  return base.copyWith(
    fontSize: 24 * _inAppScale(tt),
    fontFamily: 'Roboto',
    fontVariations: const [],
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 28 / 24,
    color: _ink,
  );
}

/// Player artist: 16 / regular at 70%.
TextStyle playerArtistStyle(TextTheme tt) => tt.bodyLarge!.copyWith(
  fontSize: 16 * _inAppScale(tt),
  fontFamily: 'Roboto',
  fontVariations: const [],
  fontWeight: FontWeight.w400,
  color: _inkAt(0.7),
);

/// Player times: 13 / medium at 80%.
TextStyle playerTimeStyle(TextTheme tt) => tt.bodyMedium!.copyWith(
  fontFamily: 'Roboto',
  fontVariations: const [],
  fontSize: 13 * (tt.bodyMedium!.fontSize! / 14),
  fontWeight: FontWeight.w500,
  fontFeatures: const [FontFeature.tabularFigures()],
  color: _inkAt(0.8),
);

/// The in-app text size setting (1.0 at Standard), read from the theme.
double _inAppScale(TextTheme tt) => tt.bodyMedium!.fontSize! / 14;
