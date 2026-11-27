import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/sound.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../widgets/common.dart';

void showEqualizer(BuildContext context) => showBigaSheet(context, (ctx) => const _EqualizerSheet());

class _EqualizerSheet extends ConsumerStatefulWidget {
  const _EqualizerSheet();

  @override
  ConsumerState<_EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends ConsumerState<_EqualizerSheet> {
  AndroidEqualizerParameters? _params;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final handler = ref.read(audioHandlerProvider);
    if (handler.androidAudioSessionId == null) {
      setState(() => _error = 'Play a track on Android to activate the device equalizer.');
      return;
    }
    try {
      final p = await handler.equalizer.parameters.timeout(const Duration(seconds: 4));
      if (mounted) setState(() => _params = p);
    } catch (_) {
      if (mounted) setState(() => _error = 'The equalizer needs a supported Android audio session.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    final p = _params;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Equalizer', style: tt.headlineMedium)),
                Switch(
                  value: settings.eqEnabled,
                  onChanged: p == null
                      ? null
                      : (v) {
                          ref.read(settingsProvider.notifier).update((s) => s.copyWith(eqEnabled: v));
                          unawaited(applyEqualizer(ref.read(audioHandlerProvider), ref.read(settingsProvider)));
                        },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Fine-tune the frequencies. Make it yours.', style: tt.bodyMedium),
            const SizedBox(height: 20),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(_error!, style: tt.bodyLarge),
              )
            else if (p == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
              )
            else ...[
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final preset in EqPreset.values) ...[
                      PillChip(
                        label: preset.label,
                        selected: settings.eqEnabled && settings.eqPreset == preset.name,
                        onTap: () => _applyPreset(preset, p),
                      ),
                      const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 240),
                opacity: settings.eqEnabled ? 1 : 0.4,
                child: SizedBox(
                  height: 230,
                  child: Row(
                    children: [
                      for (final band in p.bands)
                        Expanded(
                          child: Column(
                            children: [
                              Text(_gainLabel(settings.eqGains[band.index] ?? 0), style: tt.bodySmall),
                              Expanded(
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: Slider(
                                    value: (settings.eqGains[band.index] ?? 0).clamp(p.minDecibels, p.maxDecibels),
                                    min: p.minDecibels,
                                    max: p.maxDecibels,
                                    activeColor: accent,
                                    thumbColor: BigaColors.text,
                                    onChanged: settings.eqEnabled
                                        ? (v) {
                                            ref
                                                .read(settingsProvider.notifier)
                                                .update(
                                                  (s) =>
                                                      s.copyWith(eqGains: {...s.eqGains, band.index: v}, eqPreset: ''),
                                                );
                                            unawaited(
                                              applyEqualizer(
                                                ref.read(audioHandlerProvider),
                                                ref.read(settingsProvider),
                                              ),
                                            );
                                          }
                                        : null,
                                  ),
                                ),
                              ),
                              Text(_freqLabel(band.centerFrequency), style: tt.bodySmall),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(child: Text('Bass boost', style: tt.titleMedium)),
                  Text(settings.bassBoost == 0 ? 'Off' : '+${settings.bassBoost.round()} dB', style: tt.bodyMedium),
                ],
              ),
              Slider(
                value: settings.bassBoost.clamp(0, 12),
                max: 12,
                divisions: 12,
                activeColor: accent,
                label: '+${settings.bassBoost.round()} dB',
                onChanged: (v) {
                  ref.read(settingsProvider.notifier).update((s) => s.copyWith(bassBoost: v));
                  unawaited(applyEqualizer(ref.read(audioHandlerProvider), ref.read(settingsProvider)));
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text('Loudness', style: tt.titleMedium)),
                  Text(
                    settings.loudnessBoost == 0 ? 'Off' : '+${settings.loudnessBoost.round()} dB',
                    style: tt.bodyMedium,
                  ),
                ],
              ),
              Slider(
                value: settings.loudnessBoost.clamp(0, 10),
                max: 10,
                divisions: 10,
                activeColor: accent,
                label: '+${settings.loudnessBoost.round()} dB',
                onChanged: (v) {
                  ref.read(settingsProvider.notifier).update((s) => s.copyWith(loudnessBoost: v));
                  unawaited(ref.read(audioHandlerProvider).setLoudnessBoost(v));
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _applyPreset(EqPreset preset, AndroidEqualizerParameters p) {
    final gains = presetGains(preset, [for (final b in p.bands) b.centerFrequency], p.minDecibels, p.maxDecibels);
    ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(eqEnabled: true, eqGains: gains, eqPreset: preset.name));
    unawaited(applyEqualizer(ref.read(audioHandlerProvider), ref.read(settingsProvider)));
  }

  String _gainLabel(double g) => '${g >= 0 ? '+' : ''}${g.toStringAsFixed(0)}';

  String _freqLabel(double hz) =>
      hz >= 1000 ? '${(hz / 1000).toStringAsFixed(hz >= 10000 ? 0 : 1)}k' : hz.toStringAsFixed(0);
}
