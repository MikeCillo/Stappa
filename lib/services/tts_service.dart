import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../l10n/app_strings.dart';

/// Lettura vocale nella lingua dell'app. Un solo elemento alla volta, identificato da un ID.
class TtsService extends ChangeNotifier {
  FlutterTts? _engine;
  String? _speakingId;
  int _session = 0; // cambia a ogni nuova lettura o stop
  Completer<void>? _chunk; // frammento in corso

  AppLanguage language = AppLanguage.it;
  AppLanguage? _applied; // lingua impostata sul motore

  String? get speakingId => _speakingId;
  bool get isSpeaking => _speakingId != null;

  Future<FlutterTts> _prepare() async {
    var engine = _engine;
    if (engine == null) {
      engine = FlutterTts();
      engine.setCompletionHandler(_finishChunk);
      engine.setErrorHandler((_) => _finishChunk());
      // 0.5 è la velocità naturale sia su iOS sia su Android (il plugin raddoppia).
      await engine.setSpeechRate(0.5);
      _engine = engine;
    }
    if (_applied != language) {
      await engine.setLanguage(language.ttsCode);
      _applied = language;
    }
    // Ripetuto a ogni lettura: il microfono cambia la sessione audio.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await engine.setSharedInstance(true);
      await applyIosPlayback((options) => engine!.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback, options));
    }
    return engine;
  }

  void _finishChunk() {
    final c = _chunk;
    _chunk = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Avvia la lettura di [id], oppure la ferma se è già in corso.
  /// Restituisce false se la voce non è disponibile.
  Future<bool> toggle(String id, String text) async {
    if (_speakingId == id) {
      await stop();
      return true;
    }
    final session = ++_session;
    _finishChunk();
    _speakingId = id;
    notifyListeners();
    var ok = true;
    try {
      final engine = await _prepare();
      await engine.stop();
      for (final part in splitForSpeech(text)) {
        if (session != _session) break;
        final done = _chunk = Completer<void>();
        if (await engine.speak(part) != 1) {
          ok = false;
          break;
        }
        await done.future;
      }
    } catch (_) {
      ok = false;
    }
    if (session != _session) return true; // sostituita o fermata
    _speakingId = null;
    notifyListeners();
    return ok;
  }

  Future<void> stop() async {
    if (_speakingId == null) return;
    _session++;
    _speakingId = null;
    _finishChunk();
    final stopping = _engine?.stop();
    // Notifica rimandata: stop() viene chiamato anche dai dispose().
    await null;
    notifyListeners();
    try {
      await stopping;
    } catch (_) {}
  }
}

/// Spezza i testi lunghi a fine frase (Android limita la lunghezza per lettura).
List<String> splitForSpeech(String text, {int max = 1000}) {
  final parts = <String>[];
  var current = '';
  for (final sentence in text.split(RegExp(r'(?<=[.!?])\s+|\n+'))) {
    if (current.isNotEmpty && current.length + sentence.length + 1 > max) {
      parts.add(current);
      current = '';
    }
    current = current.isEmpty ? sentence : '$current $sentence';
  }
  if (current.trim().isNotEmpty) parts.add(current);
  return parts;
}

/// Categoria "playback": l'audio esce anche col selettore silenzioso attivo.
/// iOS può rifiutare `defaultToSpeaker` fuori da `playAndRecord`; in quel caso
/// si riprova senza, perché "playback" usa già l'altoparlante.
Future<void> applyIosPlayback(
    Future<dynamic> Function(List<IosTextToSpeechAudioCategoryOptions>)
        setCategory) async {
  const mix = IosTextToSpeechAudioCategoryOptions.mixWithOthers;
  final ok = await setCategory(
      [IosTextToSpeechAudioCategoryOptions.defaultToSpeaker, mix]);
  if (ok != 1) await setCategory([mix]);
}
