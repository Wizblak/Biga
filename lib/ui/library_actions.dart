import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/media_store.dart';
import '../state/providers.dart';
import 'widgets/common.dart';

/// Asks for music access (READ_MEDIA_AUDIO on Android 13+, storage before),
/// then scans. Returns true when the scan ran.
Future<bool> requestAccessAndScan(BuildContext context, WidgetRef ref, {bool quiet = false}) async {
  final sdk = await const MediaStoreBridge().sdkInt();
  final permission = sdk >= 33 ? Permission.audio : Permission.storage;
  var status = await permission.status;
  if (!status.isGranted) {
    if (quiet) return false;
    status = await permission.request();
  }
  if (sdk >= 33 && !quiet) {
    // Lets Biga show playback controls in the notification shade on Android
    // 13+. Not required. Asked only when the listener taps, never at launch.
    await Permission.notification.request();
  }
  if (!status.isGranted) {
    if (context.mounted && !quiet) {
      showBigaSnack(context, 'Music access was not granted. You can still import individual files.');
      if (status.isPermanentlyDenied) await openAppSettings();
    }
    return false;
  }
  final ok = await ref.read(libraryProvider.notifier).scan();
  if (!ok && context.mounted && !quiet) {
    showBigaSnack(context, 'Your library could not be scanned. Please try again.');
  }
  return ok;
}

Future<void> importAudioFiles(BuildContext context, WidgetRef ref) async {
  final files = await FilePicker.pickFiles(type: FileType.audio);
  if (files.isEmpty) return;
  try {
    final n = await ref.read(libraryProvider.notifier).importFiles(files);
    if (context.mounted) {
      showBigaSnack(context, n == 0 ? 'Those files are already in Biga.' : 'Added $n ${n == 1 ? 'song' : 'songs'}.');
    }
  } catch (_) {
    if (context.mounted) {
      showBigaSnack(context, 'The files could not be imported. Try choosing audio files stored on this device.');
    }
  }
}
