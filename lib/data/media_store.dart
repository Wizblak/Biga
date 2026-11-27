import 'package:flutter/services.dart';

/// Thin bridge to the Kotlin MediaStore code in MainActivity.kt.
class MediaStoreBridge {
  const MediaStoreBridge();

  static const _channel = MethodChannel('app.biga/media');

  /// Raw rows from MediaStore.Audio. Each map holds id, uri, title, artist,
  /// album, albumId, durationMs, dateAddedMs, track, year, path, mime, displayName.
  Future<List<Map<dynamic, dynamic>>> querySongs() async {
    final rows = await _channel.invokeListMethod<Map<dynamic, dynamic>>('querySongs');
    return rows ?? const [];
  }

  /// Embedded or MediaStore artwork for [uri], scaled to about [size] px.
  /// Returns null when the file has none.
  Future<Uint8List?> artwork(String uri, {int size = 512}) async {
    try {
      return await _channel.invokeMethod<Uint8List>('artwork', {'uri': uri, 'size': size});
    } on PlatformException {
      return null;
    }
  }

  /// Reads tags from a local file (used for imported files).
  Future<Map<dynamic, dynamic>?> readTags(String path) async {
    try {
      return await _channel.invokeMapMethod<dynamic, dynamic>('readTags', {'path': path});
    } on PlatformException {
      return null;
    }
  }

  /// Approximate loudness of [uri] in dBFS (RMS), or null if it can't be measured.
  Future<double?> loudness(String uri) async {
    try {
      return await _channel.invokeMethod<double>('loudness', {'uri': uri});
    } on PlatformException {
      return null;
    }
  }

  Future<int> sdkInt() async => await _channel.invokeMethod<int>('sdkInt') ?? 33;
}
