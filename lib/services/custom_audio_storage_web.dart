import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'custom_audio_storage.dart';

@JS('adzanIdbSave')
external JSPromise<JSBoolean> _jsIdbSave(
  JSString key,
  JSString fileName,
  JSString mimeType,
  JSUint8Array bytes,
);

@JS('adzanIdbLoad')
external JSPromise<JSAny?> _jsIdbLoad(JSString key);

@JS('adzanIdbDelete')
external JSPromise<JSBoolean> _jsIdbDelete(JSString key);

Future<StoredCustomAudio> saveAudio({
  required String key,
  required String fileName,
  required Uint8List bytes,
}) async {
  final mime = CustomAudioStorage.inferMimeType(fileName);
  await _jsIdbSave(
    key.toJS,
    fileName.toJS,
    mime.toJS,
    bytes.toJS,
  ).toDart;

  return StoredCustomAudio(
    key: key,
    fileName: fileName,
    mimeType: mime,
    bytes: bytes,
  );
}

Future<StoredCustomAudio?> loadAudio(String key) async {
  try {
    final result = await _jsIdbLoad(key.toJS).toDart;
    if (result == null || !result.isA<JSObject>()) return null;

    final obj = result as JSObject;
    final fileNameAny = obj['fileName'];
    final mimeAny = obj['mimeType'];
    final bytesAny = obj['bytes'];

    if (bytesAny == null) return null;

    final fileName =
        fileNameAny != null ? (fileNameAny as JSString).toDart : 'audio_kustom';
    final mimeType =
        mimeAny != null ? (mimeAny as JSString).toDart : 'audio/mpeg';
    final bytes = (bytesAny as JSUint8Array).toDart;

    return StoredCustomAudio(
      key: key,
      fileName: fileName,
      mimeType: mimeType,
      bytes: bytes,
    );
  } catch (_) {
    return null;
  }
}

Future<void> deleteAudio(String key) async {
  try {
    await _jsIdbDelete(key.toJS).toDart;
  } catch (_) {}
}
