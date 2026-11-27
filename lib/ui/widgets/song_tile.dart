import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import 'artwork.dart';
import 'pressable.dart';

const kSongTileHeight = 76.0;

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
        height: kSongTileHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter - 4),
          child: Row(children: [
            if (leadingNumber != null)
              SizedBox(
                width: 36,
                child: Text('$leadingNumber',
                    style: tt.bodyMedium!.copyWith(color: isCurrent ? accent : BigaColors.textFaint)),
              ),
            if (showArt) ...[
              Stack(children: [
                Artwork(song: song, size: 54, radius: 14, iconScale: 0.42),
                if (isCurrent)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: BigaColors.background.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(child: WaveMark(size: 24, color: accent)),
                    ),
                  ),
              ]),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleMedium!.copyWith(color: isCurrent ? accent : null)),
                  const SizedBox(height: 4),
                  Text(subtitle ?? '${song.artist}  ·  ${formatDuration(song.duration)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
                ],
              ),
            ),
            trailing ??
                BigaIconButton(
                  icon: Icons.more_vert_rounded,
                  tooltip: 'Options for ${song.title}',
                  size: 22,
                  color: BigaColors.textMuted,
                  onPressed: () => showSongOptions(context, song),
                ),
          ]),
        ),
      ),
    );
  }
}
