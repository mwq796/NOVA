import 'dart:typed_data';

import 'file_download_io.dart'
    if (dart.library.js_interop) 'file_download_web.dart' as impl;

/// Saves or downloads [bytes] as [filename] and returns a user-friendly status message.
Future<String> saveOrDownloadFile(Uint8List bytes, String filename) {
  return impl.saveOrDownloadFile(bytes, filename);
}
