import 'dart:typed_data';

import 'custom_audio_storage_io.dart'
    if (dart.library.js_interop) 'custom_audio_storage_web.dart' as impl;

/// Representasi file audio kustom yang disimpan di IndexedDB (Web) atau penyimpanan lokal (Native).
class StoredCustomAudio {
  const StoredCustomAudio({
    required this.key,
    required this.fileName,
    required this.mimeType,
    this.bytes,
    this.filePath,
  });

  final String key;
  final String fileName;
  final String mimeType;
  final Uint8List? bytes;
  final String? filePath;
}

abstract class CustomAudioStorage {
  static Future<StoredCustomAudio> saveAudio({
    required String key,
    required String fileName,
    required Uint8List bytes,
  }) =>
      impl.saveAudio(key: key, fileName: fileName, bytes: bytes);

  static Future<StoredCustomAudio?> loadAudio(String key) =>
      impl.loadAudio(key);

  static Future<void> deleteAudio(String key) => impl.deleteAudio(key);

  static String inferMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.m4a') || lower.endsWith('.aac')) return 'audio/mp4';
    if (lower.endsWith('.flac')) return 'audio/flac';
    return 'audio/mpeg';
  }
}
