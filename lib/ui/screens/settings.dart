import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/sound.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../data/backup.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../library_actions.dart';
import '../routes.dart';
import '../sheets.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import 'equalizer_sheet.dart';
import 'playback_sheet.dart';

const kAppVersion = '2.2.0';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final lib = ref.watch(libraryProvider);
    final hasSong = ref.watch(currentSongProvider.select((x) => x != null));
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: BigaBackBar()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 8, BigaSpace.gutter, 4),
              child: Text('Make it yours', style: tt.displaySmall),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 0, BigaSpace.gutter, 8),
              child: Text('A little more you.', style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted)),
            ),
          ),
          SliverList.list(
            children: [
              _NavRow(
                icon: Icons.insights_rounded,
                title: 'Your listening',
                subtitle: 'Top songs, artists and genres, and time listened',
                onTap: () => openStats(context),
              ),
              const _Group('Appearance'),
              _Segmented<AppearanceMode>(
                title: 'Theme',
                values: AppearanceMode.values,
                selected: s.appearance,
                label: (m) => m.label,
                onSelect: (m) => n.update((x) => x.copyWith(appearance: m)),
              ),
              for (final mode in AccentMode.values)
                _Choice(
                  title: mode.label,
                  subtitle: mode.detail,
                  selected: s.accentMode == mode,
                  onTap: () => n.update((x) => x.copyWith(accentMode: mode)),
                ),
              _SwitchRow(
                title: 'AMOLED black',
                subtitle: 'Pure black backgrounds in dark mode',
                value: s.amoled,
                onChanged: (v) => n.update((x) => x.copyWith(amoled: v)),
              ),
              _Segmented<TextSize>(
                title: 'Typography size',
                values: TextSize.values,
                selected: s.textSize,
                label: (t) => t.label,
                onSelect: (t) => n.update((x) => x.copyWith(textSize: t)),
              ),
              const _Group('Motion and feel'),
              _Segmented<MotionLevel>(
                title: 'Animation intensity',
                caption: 'System reduced-motion preferences are always respected.',
                values: MotionLevel.values,
                selected: s.motion,
                label: (m) => m.label,
                onSelect: (m) => n.update((x) => x.copyWith(motion: m)),
              ),
              _SwitchRow(
                title: 'Touch feedback',
                subtitle: 'Subtle haptics, thoughtful moments',
                value: s.haptics,
                onChanged: (v) => n.update((x) => x.copyWith(haptics: v)),
              ),
              const _Group('Listening'),
              _NavRow(
                icon: Icons.equalizer_rounded,
                title: 'Equalizer',
                subtitle: 'Shape your sound.',
                onTap: () => showEqualizer(context),
              ),
              _NavRow(
                icon: Icons.speed_rounded,
                title: 'Speed and volume',
                subtitle: 'Playing at ${speedLabel(s.speed)}, volume ${(s.volume * 100).round()}%',
                onTap: () => showPlaybackSheet(context),
              ),
              _Segmented<int>(
                title: 'Crossfade',
                caption: 'Fades each song out and the next one in.',
                values: const [0, 2, 4, 6, 8, 12],
                selected: s.crossfadeSec,
                label: (v) => v == 0 ? 'Off' : '${v}s',
                onSelect: (v) {
                  n.update((x) => x.copyWith(crossfadeSec: v));
                  ref.read(audioHandlerProvider).setCrossfade(Duration(seconds: v));
                },
              ),
              _SwitchRow(
                title: 'Even out volume',
                subtitle: 'Measures each song once, then plays quiet and loud songs at a similar level.',
                value: s.normalize,
                onChanged: (v) {
                  n.update((x) => x.copyWith(normalize: v));
                  ref.read(audioHandlerProvider).setNormalize(v);
                },
              ),
              _SwitchRow(
                title: 'Remember position in long tracks',
                subtitle: 'Audiobooks, podcasts and mixes over 20 minutes continue where you stopped.',
                value: s.resumeLongTracks,
                onChanged: (v) => n.update((x) => x.copyWith(resumeLongTracks: v)),
              ),
              _SwitchRow(
                title: 'Automatic lyrics',
                subtitle: 'Find lyrics when you open the lyrics view. Sends the song title, artist, album and length to LRCLIB; saves results for offline listening.',
                value: s.autoLyrics,
                onChanged: (v) => n.update((x) => x.copyWith(autoLyrics: v)),
              ),
              const _Group('Your library'),
              _NavRow(
                icon: Icons.graphic_eq_rounded,
                title: lib.status == ScanStatus.scanning ? 'Updating your music...' : 'Scan my music',
                subtitle: 'Find MP3, FLAC, WAV, AAC, OGG and Opus files on your phone.',
                onTap: lib.status == ScanStatus.scanning
                    ? null
                    : () async {
                        final ok = await requestAccessAndScan(context, ref);
                        if (ok && context.mounted) {
                          showBigaSnack(context, 'Found ${ref.read(libraryIndexProvider).songs.length} songs.');
                        }
                      },
              ),
              _NavRow(
                icon: Icons.file_open_rounded,
                title: 'Import audio files',
                subtitle: 'Choose files without a full-library scan',
                onTap: () => importAudioFiles(context, ref),
              ),
              _NavRow(
                icon: Icons.restore_rounded,
                title: 'Restore removed songs',
                subtitle: 'Bring back songs you removed from Biga',
                onTap: () async {
                  await ref.read(libraryProvider.notifier).restoreRemoved();
                  if (context.mounted) showBigaSnack(context, 'Your collection is restored.');
                },
              ),
              const _Group('Backup'),
              _NavRow(
                icon: Icons.ios_share_rounded,
                title: 'Export backup',
                subtitle: 'Playlists, favorites, lyrics, and preferences',
                onTap: () => _export(context, ref),
              ),
              _NavRow(
                icon: Icons.settings_backup_restore_rounded,
                title: 'Restore backup',
                subtitle: 'Audio files are not included in backups',
                onTap: () => _restore(context, ref),
              ),
              const _Group('About'),
              Padding(
                padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 4, BigaSpace.gutter, 0),
                child: Text(
                  'Biga $kAppVersion\nPrivate by design. No account. No ads.\nManrope font licensed under SIL Open Font License 1.1.',
                  style: tt.bodyMedium!.copyWith(height: 1.6),
                ),
              ),
              SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final text = Backup.encode(
        collections: ref.read(collectionsProvider),
        settings: ref.read(settingsProvider),
        lyrics: Backup.allLyrics(),
        songs: ref.read(libraryIndexProvider).songs,
      );
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final uri = await FilePicker.saveFile(
        fileName: 'biga-backup-$date.json',
        bytes: Uint8List.fromList(utf8.encode(text)),
        mimeType: 'application/json',
      );
      if (uri != null && context.mounted) showBigaSnack(context, 'Your collection is backed up.');
    } catch (_) {
      if (context.mounted) showBigaSnack(context, 'The backup could not be saved. Please try again.');
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || !context.mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Restore your collection?',
      message: 'This replaces your playlists, favorites, lyrics, and preferences. Your audio files stay untouched.',
      confirm: 'Restore',
    );
    if (!ok) return;
    try {
      final f = files.first;
      final len = await f.length() ?? 0;
      if (len > Backup.maxBytes) throw const BackupException('Choose a backup smaller than 20 MB.');
      final text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
      final r = Backup.decode(text, songs: ref.read(libraryIndexProvider).songs);
      ref.read(collectionsProvider.notifier).replace(r.collections);
      ref.read(settingsProvider.notifier).replace(r.settings);
      unawaited(applySound(ref.read(audioHandlerProvider), r.settings));
      await Backup.writeLyrics(r.lyrics);
      if (context.mounted) showBigaSnack(context, 'Your collection is restored.');
    } on BackupException catch (e) {
      if (context.mounted) showBigaSnack(context, e.message);
    } catch (_) {
      if (context.mounted) showBigaSnack(context, 'This backup could not be restored.');
    }
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title);
  final String title;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 36, BigaSpace.gutter, 10), child: Eyebrow(title));
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleMedium),
                  const SizedBox(height: 3),
                  Text(subtitle, style: tt.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Pressable(
      onTap: () => onChanged(!value),
      scale: 0.99,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleMedium),
                  const SizedBox(height: 3),
                  Text(subtitle, style: tt.bodyMedium!.copyWith(height: 1.4)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _Choice extends ConsumerWidget {
  const _Choice({required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentProvider);
    final tt = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      scale: 0.99,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.titleMedium),
                  const SizedBox(height: 3),
                  Text(subtitle, style: tt.bodyMedium),
                ],
              ),
            ),
            AnimatedContainer(
              duration: Motion.d(context, 220),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? accent : Colors.transparent,
                border: Border.all(color: selected ? accent : BigaColors.textFaint, width: 2),
              ),
              child: selected ? Icon(Icons.check_rounded, size: 16, color: BigaColors.background) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Segmented<T> extends ConsumerWidget {
  const _Segmented({
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelect,
    this.caption,
  });
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelect;
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 14, BigaSpace.gutter, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: tt.titleMedium),
          if (caption != null) ...[const SizedBox(height: 3), Text(caption!, style: tt.bodyMedium)],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final v in values) PillChip(label: label(v), selected: v == selected, onTap: () => onSelect(v)),
            ],
          ),
        ],
      ),
    );
  }
}
