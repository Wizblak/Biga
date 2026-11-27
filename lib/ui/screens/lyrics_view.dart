import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../data/lyrics_service.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/common.dart';

/// Full lyrics: synced lines glide to center, the sung line is bright, the
/// rest recede. Tap a line to jump there.
class LyricsView extends ConsumerWidget {
  const LyricsView({super.key, required this.song});
  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(lyricsForSongProvider(song));
    return AnimatedSwitcher(
      duration: Motion.d(context, 360),
      child: result.when(
        loading: () => const _Message(
          key: ValueKey('loading'),
          title: 'The words, closer',
          message: 'Looking for lyrics that match this recording.',
          busy: true,
        ),
        error: (_, _) => _Missing(song: song, reason: LyricsMissingReason.notFound),
        data: (r) => switch (r) {
          LyricsFound(:final lyrics) when lyrics.kind == LyricsKind.instrumental => const _Message(
            key: ValueKey('instrumental'),
            title: 'Let the music speak.',
            message: 'This recording is listed as instrumental.',
          ),
          LyricsFound(:final lyrics) when lyrics.isSynced => _SyncedLyrics(
            key: ValueKey('s${song.id}'),
            lyrics: lyrics,
          ),
          LyricsFound(:final lyrics) => _PlainLyrics(key: ValueKey('p${song.id}'), lyrics: lyrics),
          LyricsMissing(:final reason) => _Missing(key: ValueKey('m$reason'), song: song, reason: reason),
        },
      ),
    );
  }
}

class _SyncedLyrics extends ConsumerStatefulWidget {
  const _SyncedLyrics({super.key, required this.lyrics});
  final Lyrics lyrics;

  @override
  ConsumerState<_SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends ConsumerState<_SyncedLyrics> {
  late List<GlobalKey> _keys;
  int _current = -2;
  DateTime _userScrolledAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.lyrics.lines.length, (_) => GlobalKey());
  }

  void _follow(int index) {
    if (index < 0 || index >= _keys.length) return;
    if (DateTime.now().difference(_userScrolledAt) < const Duration(seconds: 4)) return;
    final ctx = _keys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, alignment: 0.32, duration: Motion.d(context, 600), curve: BigaCurves.emphasized);
  }

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    // Show a line a beat early so the eye arrives as the voice does.
    final index = widget.lyrics.indexAt(pos + const Duration(milliseconds: 250));
    if (index != _current) {
      _current = index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _follow(index);
      });
    }
    final tt = Theme.of(context).textTheme;
    final accent = ref.watch(accentProvider);
    final lines = widget.lyrics.lines;
    return NotificationListener<UserScrollNotification>(
      onNotification: (_) {
        _userScrolledAt = DateTime.now();
        return false;
      },
      child: ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.1, 0.82, 1],
        ).createShader(r),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(BigaSpace.gutter + 8, 40, BigaSpace.gutter + 8, 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < lines.length; i++)
                GestureDetector(
                  key: _keys[i],
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _userScrolledAt = DateTime.fromMillisecondsSinceEpoch(0);
                    ref.read(audioHandlerProvider).seek(lines[i].time);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: AnimatedDefaultTextStyle(
                      duration: Motion.d(context, 380),
                      curve: BigaCurves.standard,
                      style: tt.headlineMedium!.copyWith(
                        height: 1.22,
                        color: i == index
                            ? _text(context)
                            : (i < index
                                  ? _text(context).withValues(alpha: 0.32)
                                  : _text(context).withValues(alpha: 0.42)),
                        shadows: i == index
                            ? [Shadow(color: accent.withValues(alpha: 0.35), blurRadius: 24)]
                            : const [],
                      ),
                      child: Text(lines[i].text.isEmpty ? '♪' : lines[i].text),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlainLyrics extends StatelessWidget {
  const _PlainLyrics({super.key, required this.lyrics});
  final Lyrics lyrics;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(BigaSpace.gutter + 8, 24, BigaSpace.gutter + 8, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow('Lyrics without timing', color: _muted(context)),
          const SizedBox(height: 20),
          Text(
            lyrics.lines.map((l) => l.text).join('\n'),
            style: tt.titleLarge!.copyWith(
              height: 1.6,
              fontWeight: FontWeight.w600,
              color: _text(context).withValues(alpha: 0.86),
            ),
          ),
        ],
      ),
    );
  }
}

class _Missing extends ConsumerWidget {
  const _Missing({super.key, required this.song, required this.reason});
  final Song song;
  final LyricsMissingReason reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, message) = switch (reason) {
      LyricsMissingReason.disabled => (
        'Your words, your way.',
        'Add a timed .lrc file to follow along, or turn on Automatic lyrics to find them online.',
      ),
      LyricsMissingReason.incompleteTags => (
        'The words can wait.',
        'Lyrics need a song title and artist. This file has incomplete tags.',
      ),
      LyricsMissingReason.offline => ('The words are still out there.', 'Connect to the internet to look for lyrics.'),
      LyricsMissingReason.busy => ('The words can wait.', 'The lyrics service is busy. Try again in a little while.'),
      LyricsMissingReason.notFound => (
        'The words are still out there.',
        'No matching lyrics are available for this recording yet.',
      ),
    };
    return _Message(
      title: title,
      message: message,
      actions: [
        FilledButton.icon(
          onPressed: () => importLyricsFor(context, ref, song),
          icon: const Icon(Icons.file_open_rounded),
          label: const Text('Import lyrics'),
        ),
        if (reason == LyricsMissingReason.disabled)
          TextButton(
            onPressed: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(autoLyrics: true)),
            child: const Text('Turn on Automatic lyrics'),
          )
        else if (reason == LyricsMissingReason.offline || reason == LyricsMissingReason.busy)
          TextButton(onPressed: () => ref.invalidate(lyricsForSongProvider(song)), child: const Text('Try again')),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({super.key, required this.title, required this.message, this.actions = const [], this.busy = false});
  final String title;
  final String message;
  final List<Widget> actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(BigaSpace.gutter + 8, 32, BigaSpace.gutter + 8, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (busy) ...[
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            const SizedBox(height: 24),
          ],
          Text(title, style: tt.headlineMedium!.copyWith(color: _text(context))),
          const SizedBox(height: 12),
          Text(message, style: tt.bodyLarge!.copyWith(color: _muted(context), height: 1.5)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 28),
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Makes the lyrics use the player's white ink in light mode too.
class PlayerInk extends InheritedWidget {
  const PlayerInk({super.key, required super.child});

  static bool active(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PlayerInk>() != null;

  @override
  bool updateShouldNotify(PlayerInk oldWidget) => false;
}

Color _text(BuildContext context) => PlayerInk.active(context) ? kOnImage : BigaColors.text;
Color _muted(BuildContext context) =>
    PlayerInk.active(context) ? kOnImage.withValues(alpha: 0.7) : BigaColors.textMuted;
