import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/common.dart';

void showSleepTimer(BuildContext context) => showBigaSheet(context, (ctx) => const _SleepSheet());

class _SleepSheet extends ConsumerStatefulWidget {
  const _SleepSheet();

  @override
  ConsumerState<_SleepSheet> createState() => _SleepSheetState();
}

class _SleepSheetState extends ConsumerState<_SleepSheet> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sleepTimerProvider);
    final notifier = ref.read(sleepTimerProvider.notifier);
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    String? remaining;
    if (state.endsAt != null) {
      remaining = formatDuration(state.endsAt!.difference(DateTime.now()));
    } else if (state.endOfSong) {
      remaining = 'Stops after this song';
    }
    void set(VoidCallback f, String msg) {
      f();
      Navigator.of(context).pop();
      showBigaSnack(context, msg);
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 4),
              child: Text('Sleep timer', style: tt.headlineMedium),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
              child: Text(
                remaining ?? 'Drift off, gently. Biga pauses when your timer ends.',
                style: tt.bodyLarge!.copyWith(color: remaining != null ? accent : BigaColors.textMuted),
              ),
            ),
            for (final m in const [15, 30, 45, 60])
              SheetAction(
                icon: Icons.bedtime_outlined,
                label: '$m minutes',
                onTap: () => set(() => notifier.start(Duration(minutes: m)), 'Sleep timer set for $m minutes'),
              ),
            SheetAction(
              icon: Icons.music_off_outlined,
              label: 'End of this song',
              onTap: () => set(notifier.endOfCurrentSong, 'Biga will pause after this song'),
            ),
            if (state.active)
              SheetAction(
                icon: Icons.close_rounded,
                label: 'Cancel timer',
                color: BigaColors.danger,
                onTap: () => set(notifier.cancel, 'Sleep timer cancelled'),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
