import 'dart:typed_data';

import '../models/bottle.dart';
import '../models/pairing_request.dart';
import '../models/pairing_result.dart';
import 'image_service.dart';

/// Errore AI con messaggio già pronto per l'utente.
class AiException implements Exception {
  final String message;
  const AiException(this.message);
  @override
  String toString() => message;
}

abstract class SommelierAiProvider {
  Future<PairingResult> suggestPairings(
    PairingRequest request, {
    List<Bottle> cellar = const [],
    List<PickedImage> photos = const [],
    List<PickedImage> afterDinnerPhotos = const [],
  });

  Future<BottleDraft> scanBottleLabel(Uint8List imageBytes, String mimeType);

  /// [avoid]: abbinamenti già noti, per chiederne di nuovi.
  Future<BottleDetails> describeBottle(Bottle bottle,
      {List<String> avoid = const []});
}
