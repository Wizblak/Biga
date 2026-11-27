import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import 'pressable.dart';

/// Large section title with an optional "View all" action.
class SectionHeader extends ConsumerWidget {
  const SectionHeader({super.key, required this.title, this.onViewAll, this.padding});
  final String title;
  final VoidCallback? onViewAll;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(BigaSpace.gutter, BigaSpace.xl, BigaSpace.gutter - 8, BigaSpace.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Text(title, style: tt.headlineMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (onViewAll != null)
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: Pressable(
                  onTap: onViewAll,
                  semanticLabel: 'View all $title',
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'View all',
                          style: tt.titleMedium!.copyWith(color: accent, fontWeight: FontWeight.w600),
                        ),
                      ),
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

/// Spaced-out capital label: "RECENTLY PLAYED".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.dot = false, this.color});
  final String text;
  final bool dot;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!.copyWith(color: color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 14),
        ],
        Flexible(
          child: Text(text.toUpperCase(), style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

/// Rounded pill chip used for filters (For you / Favorites / On device).
class PillChip extends ConsumerWidget {
  const PillChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    final surface = Theme.of(context).colorScheme.surfaceContainer;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: Motion.d(context, 260),
        curve: BigaCurves.standard,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? accent : surface,
          borderRadius: BorderRadius.circular(BigaRadii.chip),
          boxShadow: selected
              ? [BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 6))]
              : const [],
        ),
        child: AnimatedDefaultTextStyle(
          duration: Motion.d(context, 200),
          style: tt.titleSmall!.copyWith(
            color: selected ? BigaColors.background : BigaColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Calm empty state with a short message and optional actions.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.music_note_rounded,
    this.actions = const [],
  });

  final String title;
  final String message;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, color: BigaColors.textMuted, size: 32),
            ),
            const SizedBox(height: 24),
            Text(title, style: tt.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(message, style: tt.bodyMedium!.copyWith(height: 1.5), textAlign: TextAlign.center),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 28),
              Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

/// Slides and fades children in once, with a stagger by [index].
class EntranceFade extends StatefulWidget {
  const EntranceFade({super.key, required this.child, this.index = 0, this.offset = 18});
  final Widget child;
  final int index;
  final double offset;

  @override
  State<EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<EntranceFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (Motion.reduced(context)) {
        _c.value = 1;
      } else {
        Future.delayed(Duration(milliseconds: 40 * widget.index.clamp(0, 8)), () {
          if (mounted) _c.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: BigaCurves.emphasized);
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Opacity(
        opacity: curved.value,
        child: Transform.translate(offset: Offset(0, (1 - curved.value) * widget.offset), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Top bar used by pushed screens (album, artist, playlist, settings).
class BigaBackBar extends StatelessWidget implements PreferredSizeWidget {
  const BigaBackBar({super.key, this.title, this.actions = const []});
  final String? title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            const SizedBox(width: 8),
            BigaIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(
                title ?? '',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ...actions,
            if (actions.isEmpty) const SizedBox(width: 56),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

void showBigaSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
}
