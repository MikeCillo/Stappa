import 'package:material_ui/material_ui.dart';

import '../models/pairing_request.dart';
import 'translations.dart';

/// Lingue dell'app. [ttsCode] per la lettura, [sttLocale] per la dettatura.
enum AppLanguage {
  it('Italiano', 'it-IT', 'it_IT', 'italiano'),
  en('English', 'en-US', 'en_US', 'English'),
  es('Español', 'es-ES', 'es_ES', 'español'),
  fr('Français', 'fr-FR', 'fr_FR', 'français');

  final String label;
  final String ttsCode;
  final String sttLocale;

  /// Nome della lingua da indicare al sommelier.
  final String promptName;
  const AppLanguage(this.label, this.ttsCode, this.sttLocale, this.promptName);

  Locale get locale => Locale(name);

  static AppLanguage parse(Object? v) =>
      values.where((e) => e.name == v).firstOrNull ?? it;
}

/// Traduzioni con la frase italiana come chiave: i dati salvati restano in
/// italiano e si traduce solo ciò che va a schermo. Una chiave sconosciuta
/// (testo libero dell'utente, nomi propri) resta com'è.
class AppStrings {
  final AppLanguage language;
  const AppStrings(this.language);

  /// Lingua scelta nelle impostazioni; italiano se non c'è un [LanguageScope].
  static AppStrings of(BuildContext context) => AppStrings(context
          .dependOnInheritedWidgetOfExactType<LanguageScope>()
          ?.language ??
      AppLanguage.it);

  String call(String key, [Map<String, Object?> args = const {}]) {
    var text = language == AppLanguage.it
        ? key
        : translations[key]?[language.index - 1] ?? key;
    for (final e in args.entries) {
      text = text.replaceAll('{${e.key}}', '${e.value}');
    }
    return text;
  }
}

/// Porta la lingua ai widget, fogli e pagine compresi.
class LanguageScope extends InheritedWidget {
  final AppLanguage language;
  const LanguageScope(
      {super.key, required this.language, required super.child});

  @override
  bool updateShouldNotify(LanguageScope old) => old.language != language;
}

/// Il "cosa mangi a fine pasto" di una richiesta, nella lingua a schermo.
String dessertLabel(PairingRequest r, AppStrings tr) => [
      for (final d in Dessert.values)
        if (r.desserts.contains(d))
          tr(r.directAfterDinner ? d.directLabel : d.label),
      if (!r.desserts.contains(Dessert.none) && r.dessertNote.isNotEmpty)
        r.dessertNote,
    ].join(', ');

extension AppStringsContext on BuildContext {
  String tr(String key, [Map<String, Object?> args = const {}]) =>
      AppStrings.of(this)(key, args);
}
