import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/common.dart';
import 'equalizer_sheet.dart';

void showPlaybackSheet(BuildContext context) => showBigaSheet(context, (ctx) => const _PlaybackSheet());

const speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String speedLabel(double v) {
  final s = v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '.0');
  return '${s}x';
}

/// Speed and in-app volume, with a shortcut to the equalizer.
class _PlaybackSheet extends ConsumerWidget {
  const _PlaybackSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final accent = ref.watch(accentProvider);
    final handler = ref.read(audioHandlerProvider);
    final tt = Theme.of(context).textTheme;

    void setSpeed(double v) {
      final x = (v * 20).round() / 20; // 0.05 steps
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(speed: x));
      unawaited(handler.setPlaybackSpeed(x));
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Playback', style: tt.headlineMedium),
            const SizedBox(height: 4),
            Text('Speed and volume for everything you play.', style: tt.bodyMedium),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text('Speed', style: tt.titleMedium)),
                Text(speedLabel(settings.speed), style: tt.titleMedium!.copyWith(color: accent)),
              ],
            ),
            Slider(
              value: settings.speed.clamp(0.5, 2.0),
              min: 0.5,
              max: 2.0,
              divisions: 30,
              activeColor: accent,
              label: speedLabel(settings.speed),
              onChanged: setSpeed,
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final v in speedSteps) ...[
                    PillChip(
                      label: speedLabel(v),
                      selected: (settings.speed - v).abs() < 0.01,
                      onTap: () => setSpeed(v),
                    ),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(child: Text('Volume', style: tt.titleMedium)),
                Text('${(settings.volume * 100).round()}%', style: tt.titleMedium!.copyWith(color: accent)),
              ],
            ),
            Row(
              children: [
                Icon(Icons.volume_mute_rounded, color: Theme.of(context).colorScheme.onSurfaceVariant),
                Expanded(
                  child: Slider(
                    value: settings.volume.clamp(0, 1),
                    activeColor: accent,
                    onChanged: (v) {
                      ref.read(settingsProvider.notifier).update((s) => s.copyWith(volume: v));
                      unawaited(handler.setUserVolume(v));
                    },
                  ),
                ),
                Icon(Icons.volume_up_rounded, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ],
            ),
            Text("Works on top of your phone's volume buttons.", style: tt.bodySmall),
            const SizedBox(height: 20),
            SheetAction(
              icon: Icons.graphic_eq_rounded,
              label: 'Equalizer and bass boost',
              onTap: () {
                Navigator.of(context).pop();
                showEqualizer(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
