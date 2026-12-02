import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/biga_audio_handler.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../data/artwork.dart';
import '../data/collections.dart';
import '../data/library_repository.dart';
import '../data/lyrics_service.dart';
import '../data/settings.dart';
import '../data/storage.dart';
import '../domain/library_index.dart';
import '../domain/models.dart';

// ---------------------------------------------------------------------------
// Services (overridden in main.dart once audio_service is initialised).

final audioHandlerProvider = Provider<BigaAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden');
});
final artworkServiceProvider = Provider<ArtworkService>((ref) => ArtworkService());
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) => LibraryRepository());
final lyricsServiceProvider = Provider<LyricsService>((ref) => LyricsService());

// ---------------------------------------------------------------------------
// Settings

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final s = Settings.load();
    Haptics.enabled = s.haptics;
    return s;
  }

  void update(Settings Function(Settings) change) {
    state = change(state);
    Haptics.enabled = state.haptics;
    unawaited(state.save());
  }

  void replace(Settings s) => update((_) => s);
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

/// Seed color from the wallpaper (Material You). Set by the app root.
class MaterialYouSeed extends Notifier<Color?> {
  @override
  Color? build() => null;
  void set(Color? c) => state = c;
}

final materialYouSeedProvider = NotifierProvider<MaterialYouSeed, Color?>(MaterialYouSeed.new);

// ---------------------------------------------------------------------------
// Library

enum ScanStatus { idle, scanning, done, failed }

@immutable
class LibraryState {
  const LibraryState({required this.index, this.status = ScanStatus.idle, this.hasScanned = false});
  final LibraryIndex index;
  final ScanStatus status;
  final bool hasScanned;

  LibraryState copyWith({LibraryIndex? index, ScanStatus? status, bool? hasScanned}) => LibraryState(
    index: index ?? this.index,
    status: status ?? this.status,
    hasScanned: hasScanned ?? this.hasScanned,
  );
}

class LibraryNotifier extends Notifier<LibraryState> {
  LibraryRepository get _repo => ref.read(libraryRepositoryProvider);

  @override
  LibraryState build() {
    final repo = ref.read(libraryRepositoryProvider);
    return LibraryState(index: LibraryIndex(repo.cached()), hasScanned: repo.hasScanned);
  }

  /// Rescans MediaStore. Returns false if the scan failed.
  Future<bool> scan() async {
    if (state.status == ScanStatus.scanning) return true;
    state = state.copyWith(status: ScanStatus.scanning);
    try {
      final songs = await _repo.scan();
      _apply(songs);
      state = state.copyWith(status: ScanStatus.done, hasScanned: true);
      return true;
    } catch (_) {
      state = state.copyWith(status: ScanStatus.failed);
      return false;
    }
  }

  void _apply(List<Song> songs) {
    final before = state.index.byId.keys.toSet();
    state = state.copyWith(index: LibraryIndex(songs));
    final known = state.index.byId.keys.toSet();
    final gone = before.difference(known);
    if (gone.isNotEmpty) {
      unawaited(ref.read(audioHandlerProvider).removeSongs(gone));
    }
    ref.read(collectionsProvider.notifier).prune(known);
  }

  Future<int> importFiles(List<PlatformFile> files) async {
    final added = await _repo.importFiles(files);
    if (added.isNotEmpty) {
      state = state.copyWith(index: LibraryIndex([...state.index.songs, ...added]), hasScanned: true);
    }
    return added.length;
  }

  /// "Remove from Biga": hides the song; the file on the device stays.
  Future<void> remove(List<Song> songs) async {
    await _repo.hide(songs.map((s) => s.id));
    for (final s in songs) {
      await _repo.removeImported(s);
    }
    final ids = songs.map((s) => s.id).toSet();
    _apply([
      for (final s in state.index.songs)
        if (!ids.contains(s.id)) s,
    ]);
  }

  Future<void> restoreRemoved() async {
    await _repo.restoreHidden();
    await scan();
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(LibraryNotifier.new);
final libraryIndexProvider = Provider<LibraryIndex>((ref) => ref.watch(libraryProvider).index);

// ---------------------------------------------------------------------------
// Collections: favorites, playlists, stats

class CollectionsNotifier extends Notifier<Collections> {
  @override
  Collections build() => Collections.load();

  void _set(Collections c) {
    state = c;
    unawaited(c.save());
  }

  void replace(Collections c) => _set(c);

  void toggleFavorite(String id) {
    Haptics.press();
    _set(state.toggleFavorite(id));
  }

  void recordPlay(String id) => _set(state.recordPlay(id, DateTime.now().millisecondsSinceEpoch));

  Playlist createPlaylist(String name, {List<String> songIds = const []}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = Playlist(id: 'pl_$now', name: name.trim(), songIds: songIds, createdMs: now);
    _set(state.upsertPlaylist(p));
    return p;
  }

  void renamePlaylist(String id, String name) {
    final p = state.playlists.firstWhere((x) => x.id == id);
    _set(state.upsertPlaylist(p.copyWith(name: name.trim())));
  }

  void deletePlaylist(String id) => _set(state.deletePlaylist(id));

  void addToPlaylist(String playlistId, List<String> ids) => _set(state.addToPlaylist(playlistId, ids));

  void setPlaylistSongs(String playlistId, List<String> ids) {
    final p = state.playlists.firstWhere((x) => x.id == playlistId);
    _set(state.upsertPlaylist(p.copyWith(songIds: ids)));
  }

  void addBookmark(String songId, Duration at, String label) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _set(state.addBookmark(songId, Bookmark(positionMs: at.inMilliseconds, label: label, createdMs: now)));
  }

  void removeBookmark(String songId, int createdMs) => _set(state.removeBookmark(songId, createdMs));

  void prune(Set<String> known) {
    // Only prune after a real scan found songs, so a failed scan never wipes data.
    if (known.isEmpty) return;
    _set(state.pruneTo(known));
  }
}

final collectionsProvider = NotifierProvider<CollectionsNotifier, Collections>(CollectionsNotifier.new);

// ---------------------------------------------------------------------------
// Playback streams

final queueProvider = StreamProvider<List<Song>>((ref) => ref.watch(audioHandlerProvider).songs);
final currentIndexProvider = StreamProvider<int>((ref) => ref.watch(audioHandlerProvider).currentIndex);
final currentSongProvider = Provider<Song?>((ref) {
  final q = ref.watch(queueProvider).value ?? const [];
  final i = ref.watch(currentIndexProvider).value ?? -1;
  return (i >= 0 && i < q.length) ? q[i] : null;
});
final playingProvider = StreamProvider<bool>((ref) => ref.watch(audioHandlerProvider).playing);
final positionProvider = StreamProvider<Duration>((ref) => ref.watch(audioHandlerProvider).position);
final durationProvider = StreamProvider<Duration?>((ref) => ref.watch(audioHandlerProvider).duration);
final speedProvider = StreamProvider<double>((ref) => ref.watch(audioHandlerProvider).speed);
final shuffleProvider = StreamProvider<bool>((ref) => ref.watch(audioHandlerProvider).shuffleOn);
final repeatProvider = StreamProvider<RepeatSetting>((ref) => ref.watch(audioHandlerProvider).repeat);

// ---------------------------------------------------------------------------
// Color

final artworkColorProvider = FutureProvider.family<Color?, Song>((ref, song) {
  return ref.read(artworkServiceProvider).color(song);
});

/// Light or dark, resolved from settings and the phone's theme. Set by the app root.
class BrightnessNotifier extends Notifier<Brightness> {
  @override
  Brightness build() => Brightness.dark;
  void set(Brightness b) => state = b;
}

final brightnessProvider = NotifierProvider<BrightnessNotifier, Brightness>(BrightnessNotifier.new);

/// The accent the whole app uses right now, made readable for light or dark.
final accentProvider = Provider<Color>((ref) {
  final b = ref.watch(brightnessProvider);
  return BigaColors.readableAccent(ref.watch(_rawAccentProvider), b);
});

final _rawAccentProvider = Provider<Color>((ref) {
  final mode = ref.watch(settingsProvider.select((s) => s.accentMode));
  const rose = Color(0xFFDE9F98);
  switch (mode) {
    case AccentMode.signature:
      return rose;
    case AccentMode.materialYou:
      final seed = ref.watch(materialYouSeedProvider);
      if (seed == null) return rose;
      final hsl = HSLColor.fromColor(seed);
      return hsl.withLightness(0.74).withSaturation(hsl.saturation.clamp(0.3, 0.6)).toColor();
    case AccentMode.artwork:
      final song = ref.watch(currentSongProvider);
      if (song == null) return rose;
      return ref.watch(artworkColorProvider(song)).value ?? rose;
  }
});

// ---------------------------------------------------------------------------
// Sleep timer

@immutable
class SleepTimerState {
  const SleepTimerState({this.endsAt, this.endOfSong = false});
  final DateTime? endsAt;
  final bool endOfSong;
  bool get active => endsAt != null || endOfSong;
}

class SleepTimerNotifier extends Notifier<SleepTimerState> {
  Timer? _timer;
  final _songSubs = <StreamSubscription<Object?>>[];

  @override
  SleepTimerState build() {
    ref.onDispose(_cancelAll);
    return const SleepTimerState();
  }

  void _cancelAll() {
    _timer?.cancel();
    _timer = null;
    for (final sub in _songSubs) {
      sub.cancel();
    }
    _songSubs.clear();
  }

  void start(Duration d) {
    _cancelAll();
    final ends = DateTime.now().add(d);
    _timer = Timer(d, _fire);
    state = SleepTimerState(endsAt: ends);
  }

  void endOfCurrentSong() {
    _cancelAll();
    final handler = ref.read(audioHandlerProvider);
    final startIndex = handler.currentIndex.value;
    // Stops when the song finishes, including with repeat one or on the last
    // song, or when the listener skips to another song.
    _songSubs
      ..add(
        handler.songEnded.listen((_) {
          _fire();
          // The next song has just begun; leave it ready at its start.
          unawaited(handler.seek(Duration.zero));
        }),
      )
      ..add(
        handler.currentIndex.skip(1).listen((i) {
          if (i != startIndex) _fire();
        }),
      );
    state = const SleepTimerState(endOfSong: true);
  }

  void cancel() {
    _cancelAll();
    state = const SleepTimerState();
  }

  void _fire() {
    _cancelAll();
    unawaited(ref.read(audioHandlerProvider).pause());
    state = const SleepTimerState();
  }
}

final sleepTimerProvider = NotifierProvider<SleepTimerNotifier, SleepTimerState>(SleepTimerNotifier.new);

// ---------------------------------------------------------------------------
// Resume points for long tracks (audiobooks, podcasts, mixes)

abstract final class ResumeStore {
  /// Tracks at least this long remember where you stopped.
  static const minLength = Duration(minutes: 20);
  static const _margin = Duration(seconds: 30);

  static bool isLong(Song s) => s.duration >= minLength;

  static Duration? positionFor(Song s) {
    if (!isLong(s)) return null;
    final ms = Boxes.get(Boxes.resume).get(s.id);
    if (ms is! num) return null;
    final at = Duration(milliseconds: ms.toInt());
    if (at < _margin || at > s.duration - _margin) return null;
    return at;
  }

  static Future<void> save(Song s, Duration at) async {
    if (!isLong(s)) return;
    final box = Boxes.get(Boxes.resume);
    if (at > s.duration - _margin) {
      await box.delete(s.id); // finished: start from the top next time
    } else if (at >= _margin) {
      await box.put(s.id, at.inMilliseconds);
    }
  }
}

// ---------------------------------------------------------------------------
// Session persistence

class SessionStore {
  SessionStore(this.handler);
  final BigaAudioHandler handler;
  Timer? _debounce;
  final _subs = <StreamSubscription<dynamic>>[];

  void start() {
    void schedule([_]) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 2), save);
    }

    _subs
      ..add(handler.songs.listen(schedule))
      ..add(handler.currentIndex.listen(schedule))
      ..add(handler.playing.listen(schedule))
      ..add(handler.shuffleOn.listen(schedule))
      ..add(handler.repeat.listen(schedule))
      ..add(
        Stream<void>.periodic(const Duration(seconds: 10)).listen((_) {
          if (handler.isPlaying) save();
        }),
      );
  }

  Future<void> save() async {
    final cur = handler.current;
    if (cur != null) await ResumeStore.save(cur, handler.positionNow);
    final box = Boxes.get(Boxes.session);
    await box.put('session', {
      'order': [for (final s in handler.songs.value) s.id],
      'original': [for (final s in handler.originalOrder) s.id],
      'index': handler.currentIndex.value,
      'positionMs': handler.positionNow.inMilliseconds,
      'shuffle': handler.shuffleOn.value,
      'repeat': handler.repeat.value.name,
    });
  }

  Future<void> restore(LibraryIndex index) async {
    final raw = Boxes.get(Boxes.session).get('session');
    if (raw is! Map) return;
    final order = index.resolve(List<String>.from(raw['order'] as List? ?? const []));
    if (order.isEmpty) return;
    final original = index.resolve(List<String>.from(raw['original'] as List? ?? const []));
    final savedIndex = (raw['index'] as num?)?.toInt() ?? 0;
    await handler.restore(
      order,
      savedIndex.clamp(0, order.length - 1),
      Duration(milliseconds: (raw['positionMs'] as num?)?.toInt() ?? 0),
      shuffle: raw['shuffle'] == true,
      repeatMode: RepeatSetting.values.firstWhere((r) => r.name == raw['repeat'], orElse: () => RepeatSetting.off),
      original: original.isEmpty ? null : original,
    );
  }

  void dispose() {
    _debounce?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
  }
}

// ---------------------------------------------------------------------------
// UI state

enum HomeFilter { forYou, favorites, onDevice }

class HomeFilterNotifier extends Notifier<HomeFilter> {
  @override
  HomeFilter build() => HomeFilter.forYou;
  void set(HomeFilter f) => state = f;
}

final homeFilterProvider = NotifierProvider<HomeFilterNotifier, HomeFilter>(HomeFilterNotifier.new);

class SongSortNotifier extends Notifier<SongSort> {
  @override
  SongSort build() {
    final raw = Boxes.get(Boxes.settings).get('songSort');
    return SongSort.values.firstWhere((s) => s.name == raw, orElse: () => SongSort.title);
  }

  void set(SongSort s) {
    state = s;
    unawaited(Boxes.get(Boxes.settings).put('songSort', s.name));
  }
}

final songSortProvider = NotifierProvider<SongSortNotifier, SongSort>(SongSortNotifier.new);

final sortedSongsProvider = Provider<List<Song>>((ref) {
  final index = ref.watch(libraryIndexProvider);
  return index.sorted(ref.watch(songSortProvider));
});

class TabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void set(int i) => state = i;
}

final tabIndexProvider = NotifierProvider<TabIndexNotifier, int>(TabIndexNotifier.new);
