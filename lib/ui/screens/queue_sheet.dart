import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/artwork.dart';
import '../widgets/pressable.dart';

void showQueue(BuildContext context) => showBigaSheet(context, (ctx) => const _QueueSheet());

class _QueueSheet extends ConsumerWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(queueProvider).value ?? const [];
    final current = ref.watch(currentIndexProvider).value ?? -1;
    final handler = ref.read(audioHandlerProvider);
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    final upNext = queue.length - current - 1;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 20, 12),
            child: Row(
              children: [
                Expanded(child: Text('Up next', style: tt.headlineMedium)),
                Text(upNext <= 0 ? 'Nothing queued' : plural(upNext, 'song'), style: tt.bodyMedium),
              ],
            ),
          ),
          Expanded(
            child: queue.isEmpty
                ? Center(child: Text('Choose a track to begin.', style: tt.bodyLarge))
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.only(bottom: 32),
                    itemCount: queue.length,
                    onReorderItem: handler.move,
                    proxyDecorator: (child, _, anim) => Material(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(18),
                      elevation: 10,
                      child: child,
                    ),
                    itemBuilder: (context, i) {
                      final s = queue[i];
                      final isCurrent = i == current;
                      final played = i < current;
                      return Dismissible(
                        key: ValueKey('q-$i-${s.id}'),
                        direction: isCurrent ? DismissDirection.none : DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 28),
                          color: BigaColors.danger.withValues(alpha: 0.16),
                          child: Icon(Icons.remove_circle_outline_rounded, color: BigaColors.danger),
                        ),
                        onDismissed: (_) => handler.removeAt(i),
                        child: Pressable(
                          onTap: () => handler.skipToQueueItem(i),
                          scale: 0.985,
                          semanticLabel: s.title,
                          child: Opacity(
                            opacity: played ? 0.45 : 1,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? accentTint(accent, Theme.of(context).colorScheme.surfaceContainerHigh)
                                    : null,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Row(
                                children: [
                                  Artwork(song: s, size: 50, radius: 13, iconScale: 0.42),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: tt.titleMedium!.copyWith(color: isCurrent ? accent : null),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${s.artist}  ·  ${formatDuration(s.duration)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: tt.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                  ReorderableDragStartListener(
                                    index: i,
                                    child: Padding(
                                      padding: EdgeInsets.all(10),
                                      child: Icon(Icons.drag_handle_rounded, color: BigaColors.textMuted),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
