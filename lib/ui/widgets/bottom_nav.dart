import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';

class NavDestination {
  const NavDestination(this.label, this.icon, this.activeIcon);
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const kNavDestinations = [
  NavDestination('Home', Icons.home_outlined, Icons.home_rounded),
  NavDestination('Songs', Icons.music_note_outlined, Icons.music_note_rounded),
  NavDestination('Albums', Icons.album_outlined, Icons.album_rounded),
  NavDestination('Artists', Icons.person_outline_rounded, Icons.person_rounded),
  NavDestination('Playlists', Icons.queue_music_outlined, Icons.queue_music_rounded),
];

const kNavBarHeight = 92.0;

/// Custom bottom bar: a soft pill glides to the active tab and glows,
/// the icon pops with a spring, and each change ticks a light haptic.
class BigaBottomNav extends ConsumerWidget {
  const BigaBottomNav({super.key, required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final tt = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.94), bg],
          stops: const [0, 0.28, 1],
        ),
      ),
      child: SizedBox(
        height: kNavBarHeight,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth / kNavDestinations.length;
            const pillW = 64.0, pillH = 46.0;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: Motion.d(context, 420),
                  curve: BigaCurves.spring,
                  left: w * index + (w - pillW) / 2,
                  top: 14,
                  width: pillW,
                  height: pillH,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accentTint(accent, bg).withValues(alpha: 1),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.22), blurRadius: 22, spreadRadius: -2)],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < kNavDestinations.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          label: kNavDestinations[i].label,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (i != index) Haptics.tap();
                              onSelect(i);
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                const SizedBox(height: 24),
                                AnimatedScale(
                                  scale: i == index ? 1.12 : 1,
                                  duration: Motion.d(context, 380),
                                  curve: BigaCurves.spring,
                                  child: Icon(
                                    i == index ? kNavDestinations[i].activeIcon : kNavDestinations[i].icon,
                                    color: i == index ? accent : BigaColors.textMuted,
                                    size: 27,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                AnimatedDefaultTextStyle(
                                  duration: Motion.d(context, 240),
                                  style: tt.bodySmall!.copyWith(
                                    fontSize: 13.5,
                                    fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                                    color: i == index ? BigaColors.text : BigaColors.textMuted,
                                  ),
                                  // The bar has a fixed height, so its short labels grow only a
                                  // little with large fonts and shrink to fit narrow phones.
                                  child: MediaQuery.withClampedTextScaling(
                                    maxScaleFactor: 1.25,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 2),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(kNavDestinations[i].label, maxLines: 1, softWrap: false),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
