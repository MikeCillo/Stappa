import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class PickedImage {
  final Uint8List bytes;
  final String mime;
  const PickedImage(this.bytes, this.mime);
}

class ImageService {
  static final ImagePicker _picker = ImagePicker();

  /// Ridimensiona/comprime tramite image_picker prima della codifica base64.
  static Future<PickedImage?> pick(ImageSource source) async {
    final f = await _picker.pickImage(
        source: source, maxWidth: 1280, imageQuality: 80);
    return f == null ? null : _read(f);
  }

  /// Più foto dalla galleria, al massimo [limit].
  static Future<List<PickedImage>> pickMany(int limit) async {
    // La selezione multipla rifiuta limiti sotto 2.
    if (limit < 2) {
      final one = await pick(ImageSource.gallery);
      return [?one];
    }
    final files = await _picker.pickMultiImage(
        maxWidth: 1280, imageQuality: 80, limit: limit);
    // Non tutte le piattaforme applicano il limite.
    return Future.wait(files.take(limit).map(_read));
  }

  static Future<PickedImage> _read(XFile f) async {
    final name = f.path.toLowerCase();
    final mime = name.endsWith('.png') ? 'image/png' : 'image/jpeg';
    return PickedImage(await f.readAsBytes(), mime);
  }
}
