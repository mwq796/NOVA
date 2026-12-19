import 'dart:io';
import 'dart:typed_data';

/// Saves [bytes] into the device Downloads folder (or temp directory fallback).
Future<String> saveOrDownloadFile(Uint8List bytes, String filename) async {
  final safeName = filename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  if (Platform.isAndroid) {
    final downloadDir = Directory('/storage/emulated/0/Download');
    if (await downloadDir.exists()) {
      final file = File('${downloadDir.path}/$safeName');
      await file.writeAsBytes(bytes);
      return 'Saved to Downloads/$safeName';
    }
  }

  final file = File('${Directory.systemTemp.path}/$safeName');
  await file.writeAsBytes(bytes);
  return 'Saved to ${file.path}';
}
