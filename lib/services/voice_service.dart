import 'package:speech_to_text/speech_to_text.dart';

/// Wrapper su speech_to_text con locale scelto e gestione permessi.
class VoiceService {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;

  bool get isListening => _stt.isListening;

  /// Restituisce false se il permesso è negato o il riconoscimento non è disponibile.
  Future<bool> init({void Function(String status)? onStatus, void Function(String error)? onError}) async {
    try {
      _ready = await _stt.initialize();
      // Il plugin è un singleton e ignora le callback dopo la prima
      // inizializzazione: le assegniamo ogni volta a chi sta ascoltando ora.
      _stt.statusListener = onStatus;
      _stt.errorListener = (e) => onError?.call(e.errorMsg);
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  Future<bool> start(void Function(String text, bool isFinal) onResult,
      {String localeId = 'it_IT'}) async {
    if (!_ready) return false;
    await _stt.listen(
      listenOptions: SpeechListenOptions(partialResults: true, localeId: localeId),
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
    );
    return true;
  }

  Future<void> stop() => _stt.stop();
  Future<void> cancel() => _stt.cancel();
}
