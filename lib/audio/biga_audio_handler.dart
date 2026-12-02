import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../data/artwork.dart';
import '../data/collections.dart';
import '../domain/library_index.dart';
import '../domain/models.dart';
import '../domain/search.dart' as finder;

enum RepeatSetting { off, all, one }

/// Gain in dB that brings a track measured at [measuredDb] (RMS dBFS) to
/// [target]. Cuts up to 10 dB and boosts up to 6 dB.
double normalizationGain(double measuredDb, {double target = -14}) =>
    (target - measuredDb).clamp(-10.0, 6.0).toDouble();

/// Fade multiplier for crossfade at [positionMs] in a song of [durationMs].
/// [fadeIn] is true after an automatic transition. Exposed for tests.
double fadeFactor({
  required int positionMs,
  required int? durationMs,
  required int fadeMs,
  required bool continues,
  required bool fadeIn,
}) {
  if (fadeMs <= 0) return 1;
  var f = 1.0;
  if (durationMs != null && durationMs > fadeMs * 2 && continues) {
    final remaining = durationMs - positionMs;
    if (remaining < fadeMs) f = math.sin((remaining / fadeMs).clamp(0.0, 1.0) * math.pi / 2);
  }
  if (fadeIn && positionMs < fadeMs) {
    f = math.min(f, math.sin((positionMs / fadeMs).clamp(0.0, 1.0) * math.pi / 2));
  }
  return f;
}

/// Biga owns the play order itself (instead of just_audio's shuffle) so the
/// queue the user sees is always exactly what plays next.
class BigaAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  BigaAudioHandler({required this.artwork}) {
    _player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [equalizer, loudness]),
      handleInterruptions: true,
      handleAudioSessionActivation: true,
    );
    _wire();
  }

  final ArtworkService artwork;
  final equalizer = AndroidEqualizer();
  final loudness = AndroidLoudnessEnhancer();
  late final AudioPlayer _player;

  AudioPlayer get player => _player;

  final songs = BehaviorSubject<List<Song>>.seeded(const []);
  final currentIndex = BehaviorSubject<int>.seeded(-1);
  final shuffleOn = BehaviorSubject<bool>.seeded(false);
  final repeat = BehaviorSubject<RepeatSetting>.seeded(RepeatSetting.off);
  final errors = PublishSubject<String>();
  final speed = BehaviorSubject<double>.seeded(1);
  final volume = BehaviorSubject<double>.seeded(1);

  /// Measures a song's loudness in dB (cached by the caller). Set in main.dart.
  Future<double?> Function(Song song)? loudnessOf;

  /// Library and collections for Android Auto browsing. Set in main.dart.
  LibraryIndex Function()? browseIndex;
  Collections Function()? browseCollections;

  /// Returns where to resume a long track, or null. Set in main.dart.
  Duration? Function(Song song)? resumePositionOf;

  // Volume is the product of the user's level, normalization and fades.
  double _userVolume = 1;
  double _normGain = 1;
  double _fade = 1;
  double _lastVolume = -1;
  double _userBoostDb = 0;
  double _normBoostDb = 0;
  bool _normalize = false;
  Duration _crossfade = Duration.zero;
  bool _fadeInArmed = false;
  Timer? _fadeTicker;

  /// Called once per song start; used for play counts and history.
  void Function(Song song)? onSongStarted;

  List<Song> _original = const [];
  String? _lastStartedId;
  String? _publishedId;
  int _consecutiveErrors = 0;

  Song? get current {
    final i = currentIndex.value;
    final q = songs.value;
    return (i >= 0 && i < q.length) ? q[i] : null;
  }

  Stream<Duration> get position => _player.positionStream;
  Duration get positionNow => _player.position;
  Stream<Duration?> get duration => _player.durationStream;
  Stream<bool> get playing => _player.playingStream;
  bool get isPlaying => _player.playing;
  int? get androidAudioSessionId => _player.androidAudioSessionId;

  /// Fires when a song plays to its end: moving on to the next one, looping
  /// with repeat one, or finishing the queue.
  Stream<void> get songEnded => Rx.merge<void>([
    _player.positionDiscontinuityStream.where((d) => d.reason == PositionDiscontinuityReason.autoAdvance),
    _player.processingStateStream.where((s) => s == ProcessingState.completed),
  ]);

  void _wire() {
    _player.playbackEventStream.listen(
      _broadcast,
      onError: (Object e, StackTrace _) {
        _onPlaybackError();
      },
    );
    _player.playingStream.listen((_) {
      _broadcast(_player.playbackEvent);
      _syncFadeTicker();
    });
    // just_audio repeats the index on every playback event (buffering,
    // seeks, speed changes), so only act when the index or song changes.
    // Otherwise the notification and lock screen are rebuilt constantly.
    _player.currentIndexStream.listen((i) {
      if (i == null) return;
      if (i != currentIndex.value) currentIndex.add(i);
      final s = current;
      if (s == null) return;
      if (s.id != _publishedId) {
        _publishedId = s.id;
        unawaited(_publishMediaItem(s));
      }
      if (s.id != _lastStartedId) {
        _lastStartedId = s.id;
        _consecutiveErrors = 0;
        onSongStarted?.call(s);
        unawaited(_normalizeFor(s));
        unawaited(_resumeIfLong(s));
      }
    });
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        // End of queue with repeat off: rewind to the start, paused.
        _player.pause();
        _player.seek(Duration.zero, index: 0);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Speed, volume, crossfade and normalization

  Future<void> setPlaybackSpeed(double value) async {
    final v = value.clamp(0.5, 2.0).toDouble();
    speed.add(v);
    await _player.setSpeed(v);
    _broadcast(_player.playbackEvent);
  }

  Future<void> setUserVolume(double value) async {
    _userVolume = value.clamp(0.0, 1.0).toDouble();
    volume.add(_userVolume);
    await _applyVolume();
  }

  Future<void> setLoudnessBoost(double db) {
    _userBoostDb = db;
    return _applyEnhancer();
  }

  void setCrossfade(Duration d) {
    _crossfade = d;
    if (d <= Duration.zero) {
      _fadeInArmed = false;
      _fade = 1;
      unawaited(_applyVolume());
    }
    _syncFadeTicker();
  }

  void setNormalize(bool on) {
    _normalize = on;
    final s = current;
    if (on && s != null) {
      unawaited(_normalizeFor(s));
    } else {
      _setNormalization(0);
    }
  }

  /// Seeks [delta] from the current position (negative to go back).
  Future<void> skipBy(Duration delta) async {
    final dur = _player.duration;
    var target = _player.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (dur != null && target > dur) target = dur - const Duration(milliseconds: 500);
    await _player.seek(target);
  }

  @override
  Future<void> fastForward() => skipBy(const Duration(seconds: 10));

  @override
  Future<void> rewind() => skipBy(const Duration(seconds: -10));

  Future<void> _applyVolume() async {
    final v = (_userVolume * _normGain * _fade).clamp(0.0, 1.0).toDouble();
    if ((v - _lastVolume).abs() < 0.004) return;
    _lastVolume = v;
    await _player.setVolume(v);
  }

  Future<void> _applyEnhancer() async {
    final total = (_userBoostDb + _normBoostDb).clamp(0.0, 15.0).toDouble();
    try {
      await loudness.setEnabled(total > 0);
      if (total > 0) await loudness.setTargetGain(total);
    } catch (_) {
      // Some devices do not support the loudness enhancer.
    }
  }

  void _setNormalization(double gainDb) {
    _normGain = gainDb < 0 ? math.pow(10, gainDb / 20).toDouble() : 1;
    _normBoostDb = gainDb > 0 ? gainDb : 0;
    unawaited(_applyVolume());
    unawaited(_applyEnhancer());
  }

  Future<void> _normalizeFor(Song s) async {
    final measure = loudnessOf;
    if (!_normalize || measure == null) return;
    final db = await measure(s);
    if (current?.id != s.id || !_normalize) return;
    _setNormalization(db == null ? 0 : normalizationGain(db));
    // Measure the next song now so it starts at the right level.
    final next = currentIndex.value + 1;
    if (next < songs.value.length) unawaited(measure(songs.value[next]));
  }

  Future<void> _resumeIfLong(Song s) async {
    final at = resumePositionOf?.call(s);
    if (at == null || _player.position > const Duration(seconds: 5)) return;
    await _player.seek(at);
  }

  void _syncFadeTicker() {
    final want = _crossfade > Duration.zero && _player.playing;
    if (want && _fadeTicker == null) {
      _fadeTicker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tickFade());
    } else if (!want) {
      _fadeTicker?.cancel();
      _fadeTicker = null;
    }
  }

  void _tickFade() {
    final fadeMs = _crossfade.inMilliseconds;
    final pos = _player.position.inMilliseconds;
    final dur = _player.duration?.inMilliseconds;
    final continues = _player.hasNext || _player.loopMode != LoopMode.off;
    if (dur != null && continues && dur - pos < fadeMs) _fadeInArmed = true;
    if (_fadeInArmed && pos >= fadeMs && (dur == null || dur - pos >= fadeMs)) _fadeInArmed = false;
    _fade = fadeFactor(positionMs: pos, durationMs: dur, fadeMs: fadeMs, continues: continues, fadeIn: _fadeInArmed);
    unawaited(_applyVolume());
  }

  Future<void> _onPlaybackError() async {
    _consecutiveErrors++;
    errors.add('This track could not be played. Check that the file is still on your device.');
    if (_consecutiveErrors < 3 && _player.hasNext) {
      await _player.seekToNext();
      await _player.play();
    } else {
      await _player.pause();
    }
  }

  Future<void> _publishMediaItem(Song s) async {
    final item = _toItem(s);
    // The cover (or Biga's own artwork when a song has none) for the
    // notification, lock screen, car and watch. Published together with the
    // title so the lock screen doesn't flash an empty cover between songs.
    Uri? art;
    try {
      art = await (() async => await artwork.fileUri(s) ?? await artwork.fallbackUri())().timeout(
        const Duration(seconds: 2),
      );
    } catch (_) {
      art = null;
    }
    if (current?.id != s.id) return;
    mediaItem.add(art == null ? item : item.copyWith(artUri: art));
  }

  MediaItem _toItem(Song s) => MediaItem(
    id: s.id,
    title: s.title,
    artist: s.artist,
    album: s.album,
    duration: s.durationMs > 0 ? s.duration : null,
  );

  // Spoken by TalkBack on the notification and lock screen.
  static const _previousControl = MediaControl(
    androidIcon: 'drawable/audio_service_skip_previous',
    label: 'Previous track',
    action: MediaAction.skipToPrevious,
  );
  static const _playControl = MediaControl(
    androidIcon: 'drawable/audio_service_play_arrow',
    label: 'Play',
    action: MediaAction.play,
  );
  static const _pauseControl = MediaControl(
    androidIcon: 'drawable/audio_service_pause',
    label: 'Pause',
    action: MediaAction.pause,
  );
  static const _nextControl = MediaControl(
    androidIcon: 'drawable/audio_service_skip_next',
    label: 'Next track',
    action: MediaAction.skipToNext,
  );

  void _broadcast(PlaybackEvent event) {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        // The notification and lock screen show only previous, play/pause and
        // next. Seeking and ±10s stay available to headsets, cars and watches
        // through the system actions below.
        controls: [_previousControl, playing ? _pauseControl : _playControl, _nextControl],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.stop,
          MediaAction.setSpeed,
          MediaAction.playFromMediaId,
          MediaAction.playFromSearch,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: event.currentIndex,
        repeatMode: switch (repeat.value) {
          RepeatSetting.off => AudioServiceRepeatMode.none,
          RepeatSetting.all => AudioServiceRepeatMode.all,
          RepeatSetting.one => AudioServiceRepeatMode.one,
        },
        shuffleMode: shuffleOn.value ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
      ),
    );
  }

  AudioSource _source(Song s) => AudioSource.uri(Uri.parse(s.uri), tag: s.id);

  Future<void> _load(List<Song> order, int index, {Duration position = Duration.zero}) async {
    _publishedId = null;
    songs.add(List.unmodifiable(order));
    queue.add([for (final s in order) _toItem(s)]);
    if (order.isEmpty) {
      await _player.stop();
      currentIndex.add(-1);
      mediaItem.add(null);
      return;
    }
    try {
      await _player.setAudioSources(
        [for (final s in order) _source(s)],
        initialIndex: index.clamp(0, order.length - 1),
        initialPosition: position,
      );
    } on PlayerInterruptedException {
      // A newer load replaced this one.
    } catch (_) {
      errors.add('This audio action could not be completed. Try another track.');
    }
  }

  /// Replaces the queue and starts playing at [index].
  Future<void> playSongs(List<Song> list, {int index = 0, bool shuffle = false}) async {
    if (list.isEmpty) return;
    _original = List.of(list);
    var order = List.of(list);
    var start = index.clamp(0, list.length - 1);
    if (shuffle) {
      order = _shuffled(order, keepFirst: null);
      start = 0;
    } else if (shuffleOn.value) {
      order = _shuffled(order, keepFirst: list[start]);
      start = 0;
    }
    if (shuffle && !shuffleOn.value) shuffleOn.add(true);
    _lastStartedId = null;
    await _load(order, start);
    await _player.play();
  }

  /// Restores a saved session without starting playback.
  Future<void> restore(
    List<Song> order,
    int index,
    Duration position, {
    required bool shuffle,
    required RepeatSetting repeatMode,
    List<Song>? original,
  }) async {
    if (order.isEmpty) return;
    _original = original ?? List.of(order);
    shuffleOn.add(shuffle);
    await setRepeat(repeatMode);
    _lastStartedId = order[index.clamp(0, order.length - 1)].id;
    await _load(order, index, position: position);
  }

  List<Song> get originalOrder => _original;

  List<Song> _shuffled(List<Song> list, {required Song? keepFirst}) {
    final rest = [
      for (final s in list)
        if (s != keepFirst) s,
    ]..shuffle(math.Random());
    return [?keepFirst, ...rest];
  }

  Future<void> toggleShuffle() async {
    final cur = current;
    final pos = _player.position;
    final wasPlaying = _player.playing;
    if (cur == null) {
      shuffleOn.add(!shuffleOn.value);
      return;
    }
    if (!shuffleOn.value) {
      _original = List.of(songs.value);
      shuffleOn.add(true);
      final order = _shuffled(songs.value, keepFirst: cur);
      await _reloadKeepingPlayback(order, 0, pos, wasPlaying);
    } else {
      shuffleOn.add(false);
      final order = _original.isEmpty ? songs.value : _original;
      final idx = order.indexWhere((s) => s.id == cur.id);
      await _reloadKeepingPlayback(order, idx < 0 ? 0 : idx, pos, wasPlaying);
    }
    _broadcast(_player.playbackEvent);
  }

  Future<void> _reloadKeepingPlayback(List<Song> order, int index, Duration pos, bool play) async {
    await _load(order, index, position: pos);
    if (play) await _player.play();
  }

  Future<void> setRepeat(RepeatSetting mode) async {
    repeat.add(mode);
    await _player.setLoopMode(switch (mode) {
      RepeatSetting.off => LoopMode.off,
      RepeatSetting.all => LoopMode.all,
      RepeatSetting.one => LoopMode.one,
    });
    _broadcast(_player.playbackEvent);
  }

  Future<void> cycleRepeat() => setRepeat(RepeatSetting.values[(repeat.value.index + 1) % 3]);

  /// Inserts right after the current song.
  Future<void> playNext(List<Song> list) async {
    if (songs.value.isEmpty) return playSongs(list);
    final at = currentIndex.value + 1;
    final next = [...songs.value]..insertAll(at, list);
    songs.add(List.unmodifiable(next));
    _original = [..._original, ...list];
    queue.add([for (final s in next) _toItem(s)]);
    await _player.insertAudioSources(at, [for (final s in list) _source(s)]);
  }

  Future<void> addToQueue(List<Song> list) async {
    if (songs.value.isEmpty) return playSongs(list);
    final next = [...songs.value, ...list];
    songs.add(List.unmodifiable(next));
    _original = [..._original, ...list];
    queue.add([for (final s in next) _toItem(s)]);
    await _player.addAudioSources([for (final s in list) _source(s)]);
  }

  Future<void> move(int from, int to) async {
    final list = [...songs.value];
    if (from < 0 || from >= list.length || to < 0 || to >= list.length || from == to) return;
    final s = list.removeAt(from);
    list.insert(to, s);
    songs.add(List.unmodifiable(list));
    queue.add([for (final x in list) _toItem(x)]);
    await _player.moveAudioSource(from, to);
  }

  Future<void> removeAt(int index) async {
    final list = [...songs.value];
    if (index < 0 || index >= list.length) return;
    final removed = list.removeAt(index);
    _original = [
      for (final s in _original)
        if (s.id != removed.id) s,
    ];
    if (list.isEmpty) {
      await _load(const [], 0);
      return;
    }
    songs.add(List.unmodifiable(list));
    queue.add([for (final x in list) _toItem(x)]);
    await _player.removeAudioSourceAt(index);
  }

  /// Drops songs that left the library (hidden or deleted).
  Future<void> removeSongs(Set<String> ids) async {
    for (var i = songs.value.length - 1; i >= 0; i--) {
      if (ids.contains(songs.value[i].id)) await removeAt(i);
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  Future<void> togglePlay() => _player.playing ? pause() : play();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (songs.value.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  /// Restarts the song if more than 3 seconds in, as most players do.
  @override
  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3) || !_player.hasPrevious) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= songs.value.length) return;
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) => setRepeat(switch (repeatMode) {
    AudioServiceRepeatMode.one => RepeatSetting.one,
    AudioServiceRepeatMode.none => RepeatSetting.off,
    _ => RepeatSetting.all,
  });

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final want = shuffleMode != AudioServiceShuffleMode.none;
    if (want != shuffleOn.value) await toggleShuffle();
  }

  @override
  Future<void> setSpeed(double speed) => setPlaybackSpeed(speed);

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    if (!_player.playing) await stop();
  }

  // ---------------------------------------------------------------------------
  // Android Auto and other media browsers.
  //
  // Browsable ids start with `b:`. Playable ids are `p:<list>|<songId>`, so a
  // tap plays the whole list the song was shown in.

  static const _autoListLimit = 500;

  MediaItem _folder(String id, String title, {String? subtitle, Uri? art}) =>
      MediaItem(id: id, title: title, displaySubtitle: subtitle, artUri: art, playable: false);

  MediaItem _playable(String list, Song s) => MediaItem(
    id: 'p:$list|${s.id}',
    title: s.title,
    artist: s.artist,
    album: s.album,
    duration: s.durationMs > 0 ? s.duration : null,
    artUri: _albumArtUri(s),
    playable: true,
  );

  Uri? _albumArtUri(Song s) => (s.source == SongSource.device && s.albumId.isNotEmpty && s.albumId != '0')
      ? Uri.parse('content://media/external/audio/albumart/${s.albumId}')
      : null;

  List<Song> _listSongs(String list) {
    final index = browseIndex?.call();
    final c = browseCollections?.call();
    if (index == null) return const [];
    final List<Song> out;
    if (list == 'recent') {
      out = c == null ? const [] : index.resolve(c.recentlyPlayedIds(limit: 50));
    } else if (list == 'fav') {
      out = c == null ? const [] : index.resolve(c.favorites);
    } else if (list == 'all') {
      out = index.sorted(SongSort.title);
    } else if (list.startsWith('album:')) {
      out = index.albumsById[list.substring(6)]?.songs ?? const [];
    } else if (list.startsWith('artist:')) {
      out = index.artistsByName[list.substring(7)]?.songs ?? const [];
    } else if (list.startsWith('pl:')) {
      final id = list.substring(3);
      final p = c?.playlists.where((x) => x.id == id).firstOrNull;
      out = p == null ? const [] : index.resolve(p.songIds);
    } else {
      out = const [];
    }
    return out.length > _autoListLimit ? out.sublist(0, _autoListLimit) : out;
  }

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async {
    final index = browseIndex?.call();
    if (index == null) return const [];
    switch (parentMediaId) {
      case AudioService.browsableRootId:
        return [
          _folder('b:recent', 'Recently played'),
          _folder('b:albums', 'Albums'),
          _folder('b:artists', 'Artists'),
          _folder('b:playlists', 'Playlists'),
        ];
      case AudioService.recentRootId:
        return [for (final s in _listSongs('recent').take(10)) _playable('recent', s)];
      case 'b:albums':
        return [
          for (final a in index.albums.take(_autoListLimit))
            _folder('b:album:${a.id}', a.title, subtitle: a.artist, art: _albumArtUri(a.songs.first)),
        ];
      case 'b:artists':
        return [
          for (final a in index.artists.take(_autoListLimit))
            _folder('b:artist:${a.name}', a.name, subtitle: '${a.songs.length} songs'),
        ];
      case 'b:playlists':
        final c = browseCollections?.call();
        return [
          _folder('b:fav', 'Favorites'),
          _folder('b:all', 'All songs', subtitle: '${index.songs.length} songs'),
          for (final p in c?.playlists ?? const <Playlist>[]) _folder('b:pl:${p.id}', p.name),
        ];
    }
    if (parentMediaId.startsWith('b:')) {
      final list = parentMediaId.substring(2);
      return [for (final s in _listSongs(list)) _playable(list, s)];
    }
    return const [];
  }

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async {
    if (!mediaId.startsWith('p:')) return null;
    final bar = mediaId.indexOf('|');
    if (bar < 0) return null;
    final s = browseIndex?.call().byId[mediaId.substring(bar + 1)];
    return s == null ? null : _toItem(s);
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    if (!mediaId.startsWith('p:')) return;
    final bar = mediaId.indexOf('|');
    if (bar < 0) return;
    final list = _listSongs(mediaId.substring(2, bar));
    final songId = mediaId.substring(bar + 1);
    final i = list.indexWhere((s) => s.id == songId);
    if (i >= 0) {
      await playSongs(list, index: i);
    } else {
      final s = browseIndex?.call().byId[songId];
      if (s != null) await playSongs([s]);
    }
  }

  /// Voice requests such as "Hey Google, play Burna Boy on Biga".
  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) async {
    final index = browseIndex?.call();
    if (index == null || index.isEmpty) return;
    if (query.trim().isEmpty) {
      final fav = _listSongs('fav');
      await playSongs(fav.isNotEmpty ? fav : index.songs, shuffle: true);
      return;
    }
    final r = finder.search(index, query);
    if (r.artists.isNotEmpty && finder.normalize(r.artists.first.name) == finder.normalize(query)) {
      await playSongs(r.artists.first.songs, shuffle: true);
    } else if (r.albums.isNotEmpty && finder.normalize(r.albums.first.title) == finder.normalize(query)) {
      await playSongs(r.albums.first.songs);
    } else if (r.songs.isNotEmpty) {
      await playSongs(r.songs);
    } else if (r.albums.isNotEmpty) {
      await playSongs(r.albums.first.songs);
    } else if (r.artists.isNotEmpty) {
      await playSongs(r.artists.first.songs, shuffle: true);
    }
  }

  @override
  Future<List<MediaItem>> search(String query, [Map<String, dynamic>? extras]) async {
    final index = browseIndex?.call();
    if (index == null) return const [];
    return [for (final s in finder.search(index, query).songs.take(50)) _playable('all', s)];
  }
}
