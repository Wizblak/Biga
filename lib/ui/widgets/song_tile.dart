import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import 'artwork.dart';
import 'pressable.dart';

const kSongTileHeight = 72.0;

/// Row height that grows with the phone's font size, so two lines of text
/// always fit. Lists pass it as `itemExtent` to stay fast.
double songTileHeight(BuildContext context) {
  final needed = titleSubtitleHeight(context) + 2 + 16;
  return needed > kSongTileHeight ? needed : kSongTileHeight;
}

/// Height of one line of [style] at the current font size.
double textLineHeight(BuildContext context, TextStyle style) =>
    MediaQuery.textScalerOf(context).scale(style.fontSize!) * (style.height ?? 1.25) + 1;

/// Height of one title line plus one subtitle line at the current font size.
double titleSubtitleHeight(BuildContext context) {
  final tt = Theme.of(context).textTheme;
  final s = MediaQuery.textScalerOf(context);
  double line(TextStyle t) => s.scale(t.fontSize!) * (t.height ?? 1.25) + 1;
  return line(tt.titleMedium!) + line(tt.bodyMedium!);
}

/// One row in any song list. Fixed height so lists of 10,000+ songs can use
/// `itemExtent` and scroll without layout work.
class SongTile extends ConsumerWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.leadingNumber,
    this.trailing,
    this.showArt = true,
    this.subtitle,
  });

  final Song song;
  final VoidCallback onTap;
  final int? leadingNumber;
  final Widget? trailing;
  final bool showArt;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent = ref.watch(currentSongProvider.select((s) => s?.id == song.id));
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      onLongPress: () => showSongOptions(context, song),
      scale: 0.985,
      semanticLabel: '${song.title} by ${song.artist}',
      child: SizedBox(
        height: songTileHeight(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter - 4),
          child: Row(
            children: [
              if (leadingNumber != null)
                SizedBox(
                  width: 36,
                  child: Text(
                    '$leadingNumber',
                    style: tt.bodyMedium!.copyWith(color: isCurrent ? accent : BigaColors.textFaint),
                  ),
                ),
              if (showArt) ...[
                Stack(
                  children: [
                    Artwork(song: song, size: 56, radius: 12, iconScale: 0.42),
                    if (isCurrent)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: BigaColors.background.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(child: WaveMark(size: 20, color: accent)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleMedium!.copyWith(color: isCurrent ? accent : null),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle ?? '${song.artist}  ·  ${formatDuration(song.duration)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium,
                    ),
                  ],
                ),
              ),
              trailing ??
                  BigaIconButton(
                    icon: Icons.more_vert_rounded,
                    tooltip: 'Options for ${song.title}',
                    size: 20,
                    color: BigaColors.textMuted,
                    onPressed: () => showSongOptions(context, song),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
