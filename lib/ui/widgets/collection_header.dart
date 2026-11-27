import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import 'pressable.dart';

/// Play + Shuffle pair used at the top of every list.
class PlayShuffleRow extends ConsumerWidget {
  const PlayShuffleRow({super.key, required this.songs, this.padding});
  final List<Song> songs;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final handler = ref.read(audioHandlerProvider);
    final tt = Theme.of(context).textTheme;
    final disabled = songs.isEmpty;
    Widget button(String label, IconData icon, bool primary, VoidCallback onTap) => Expanded(
      child: Pressable(
        onTap: disabled ? null : onTap,
        semanticLabel: label,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: disabled ? 0.4 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: primary ? accent : Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(BigaRadii.chip),
              boxShadow: primary
                  ? [BoxShadow(color: accent.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6))]
                  : const [],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: primary ? BigaColors.background : BigaColors.text),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelLarge!.copyWith(color: primary ? BigaColors.background : BigaColors.text),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
      child: Row(
        children: [
          button('Play', Icons.play_arrow_rounded, true, () => handler.playSongs(songs)),
          const SizedBox(width: 12),
          button('Shuffle', Icons.shuffle_rounded, false, () => handler.playSongs(songs, shuffle: true)),
        ],
      ),
    );
  }
}

/// Big centered artwork + title block for album, artist and playlist pages.
class CollectionHeader extends StatelessWidget {
  const CollectionHeader({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    this.detail,
    this.accentSubtitle = true,
  });

  final Widget art;
  final String title;
  final String subtitle;
  final String? detail;
  final bool accentSubtitle;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Consumer(
      builder: (context, ref, _) {
        final accent = ref.watch(accentProvider);
        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(BigaRadii.art),
                boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 20))],
              ),
              child: art,
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
              child: Text(
                title,
                style: tt.headlineLarge,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: tt.titleMedium!.copyWith(
                color: accentSubtitle ? accent : BigaColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detail != null) ...[const SizedBox(height: 6), Text(detail!, style: tt.bodyMedium)],
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
