import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/library_index.dart';
import '../domain/models.dart';
import 'media_store.dart';

/// Loads, caches and colors album art. One cache entry per album, so a
/// 10,000-song library with 800 albums decodes at most 800 images.
class ArtworkService {
  ArtworkService({MediaStoreBridge media = const MediaStoreBridge()})
    : _media = media; // ignore: prefer_initializing_formals

  final MediaStoreBridge _media;
  // Insertion-ordered map used as an LRU.
  final _bytes = <String, Uint8List?>{};
  final _pending = <String, Future<Uint8List?>>{};
  final _colors = <String, Color?>{};
  static const _maxEntries = 160;
  Directory? _diskDir;

  static String keyFor(Song s) => LibraryIndex.albumKeyOf(s);

  Uint8List? peek(Song s) => _bytes[keyFor(s)];
  bool known(Song s) => _bytes.containsKey(keyFor(s));

  Future<Uint8List?> load(Song s) {
    final key = keyFor(s);
    if (_bytes.containsKey(key)) {
      final v = _bytes.remove(key);
      _bytes[key] = v; // mark as recently used
      return SynchronousFuture(v);
    }
    return _pending.putIfAbsent(key, () async {
      Uint8List? data;
      try {
        data = await _media.artwork(s.uri);
      } catch (_) {
        data = null; // never leave a failed load stuck in _pending
      }
      _bytes[key] = (data == null || data.isEmpty) ? null : data;
      while (_bytes.length > _maxEntries) {
        _bytes.remove(_bytes.keys.first);
      }
      _pending.remove(key);
      return _bytes[key];
    });
  }

  /// A file copy of the artwork for the media notification and lock screen.
  Future<Uri?> fileUri(Song s) async {
    final data = await load(s);
    if (data == null) return null;
    _diskDir ??= await Directory('${(await getTemporaryDirectory()).path}/art').create(recursive: true);
    final safe = keyFor(s).replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final f = File('${_diskDir!.path}/$safe.jpg');
    try {
      if (!f.existsSync()) await f.writeAsBytes(data, flush: true);
    } on FileSystemException {
      return null; // storage full: the notification falls back to Biga's cover
    }
    return f.uri;
  }

  Uri? _fallback;

  /// Biga's own cover, used on the lock screen when a song has no artwork:
  /// a warm gold gradient with the wave mark. Drawn once and kept on disk.
  Future<Uri?> fallbackUri() async {
    if (_fallback != null) return _fallback;
    try {
      _diskDir ??= await Directory('${(await getTemporaryDirectory()).path}/art').create(recursive: true);
      final f = File('${_diskDir!.path}/biga_fallback_v1.png');
      if (!f.existsSync()) await f.writeAsBytes(await renderFallbackArt(), flush: true);
      return _fallback = f.uri;
    } catch (_) {
      return null;
    }
  }

  /// Dominant, usable accent color from the artwork, or null.
  Future<Color?> color(Song s) async {
    final key = keyFor(s);
    if (_colors.containsKey(key)) return _colors[key];
    final data = await load(s);
    Color? c;
    if (data != null) {
      try {
        c = await dominantColor(data);
      } catch (_) {
        c = null;
      }
    }
    _colors[key] = c;
    return c;
  }
}

/// Picks a vivid, mid-light color from a tiny downscale of [data].
Future<Color?> dominantColor(Uint8List data) async {
  final codec = await ui.instantiateImageCodec(data, targetWidth: 24, targetHeight: 24);
  final frame = await codec.getNextFrame();
  final bd = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  frame.image.dispose();
  if (bd == null) return null;
  return pickAccent(bd.buffer.asUint8List());
}

/// Buckets pixels by hue and returns the most populated vivid bucket's
/// average, lifted so it reads on a near-black background. Exposed for tests.
Color? pickAccent(Uint8List rgba) {
  final buckets = List.generate(12, (_) => <HSLColor>[]);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final hsl = HSLColor.fromColor(Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]));
    if (hsl.saturation < 0.18 || hsl.lightness < 0.12 || hsl.lightness > 0.92) continue;
    buckets[(hsl.hue / 30).floor() % 12].add(hsl);
  }
  buckets.sort((a, b) => b.length.compareTo(a.length));
  final best = buckets.first;
  if (best.length < 6) return null;
  double h = 0, s = 0;
  for (final c in best) {
    h += c.hue;
    s += c.saturation;
  }
  h /= best.length;
  s /= best.length;
  return HSLColor.fromAHSL(1, h, s.clamp(0.35, 0.65), 0.74).toColor();
}

/// Draws the fallback cover as PNG bytes. Exposed for tests.
Future<Uint8List> renderFallbackArt({int size = 512}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final rect = ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  canvas.drawRect(
    rect,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        rect.topLeft,
        rect.bottomRight,
        const [ui.Color(0xFFB39370), ui.Color(0xFF6E5A45), ui.Color(0xFF221D19)],
        const [0, 0.55, 1],
      ),
  );
  // Five rounded bars: the Biga wave mark.
  final bar = ui.Paint()..color = const ui.Color(0xEEF4EDE5);
  final s = size / 512;
  const heights = [70.0, 130.0, 190.0, 130.0, 70.0];
  for (var i = 0; i < heights.length; i++) {
    final cx = (196 + i * 30) * s;
    final h = heights[i] * s;
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromCenter(center: ui.Offset(cx, size / 2), width: 14 * s, height: h),
        ui.Radius.circular(7 * s),
      ),
      bar,
    );
  }
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}
