import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'custom_audio_storage.dart';

const String _metaPrefix = 'custom_audio_meta_';

Future<StoredCustomAudio> saveAudio({
  required String key,
  required String fileName,
  required Uint8List bytes,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final audioDir = Directory('${dir.path}${Platform.pathSeparator}adzan_pro_audio');
  if (!await audioDir.exists()) {
    await audioDir.create(recursive: true);
  }

  final dotIdx = fileName.lastIndexOf('.');
  final ext = dotIdx != -1 ? fileName.substring(dotIdx) : '.mp3';
  final targetFile = File('${audioDir.path}${Platform.pathSeparator}$key$ext');
  await targetFile.writeAsBytes(bytes, flush: true);

  final mime = CustomAudioStorage.inferMimeType(fileName);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    '$_metaPrefix$key',
    jsonEncode({
      'fileName': fileName,
      'mimeType': mime,
      'filePath': targetFile.path,
    }),
  );

  return StoredCustomAudio(
    key: key,
    fileName: fileName,
    mimeType: mime,
    filePath: targetFile.path,
    bytes: bytes,
  );
}

Future<StoredCustomAudio?> loadAudio(String key) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('$_metaPrefix$key');
  if (raw == null) return null;

  try {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final filePath = (map['filePath'] ?? '').toString();
    final fileName = (map['fileName'] ?? 'audio_kustom').toString();
    final mimeType = (map['mimeType'] ?? 'audio/mpeg').toString();
    if (filePath.isEmpty || !await File(filePath).exists()) {
      return null;
    }
    return StoredCustomAudio(
      key: key,
      fileName: fileName,
      mimeType: mimeType,
      filePath: filePath,
    );
  } catch (_) {
    return null;
  }
}

Future<void> deleteAudio(String key) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('$_metaPrefix$key');
  if (raw != null) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final filePath = (map['filePath'] ?? '').toString();
      if (filePath.isNotEmpty) {
        final f = File(filePath);
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
  }
  await prefs.remove('$_metaPrefix$key');
}
