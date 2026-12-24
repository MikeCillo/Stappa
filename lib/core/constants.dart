/// Costanti e preset condivisi dell'app.
class AiModelPreset {
  final String id;
  final String label;
  final String description;
  const AiModelPreset(this.id, this.label, this.description);
}

class AppConstants {
  static const String geminiApiKeyFromEnv =
      String.fromEnvironment('GEMINI_API_KEY');

  static const String geminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const List<AiModelPreset> modelPresets = [
    AiModelPreset(defaultModelId, 'Gemini Helium', 'Consigliato · Veloce'),
    AiModelPreset(
        'gemini-3.5-flash-lite', 'Gemini 3.5 Flash-Lite', 'Ultra-rapido'),
    AiModelPreset('gemini-3.8-flash', 'Gemini 3.8 Flash', 'Bilanciato'),
  ];
  static const String defaultModelId = 'gemini-helium';

  static const String defaultTerritory = 'Avellino, Campania';

  /// Occasione che chiede direttamente il solo Fine Pasto.
  static const String afterDinnerOccasion = 'Fine Pasto';

  static const List<String> occasions = [
    'Cena',
    'Pranzo',
    'Aperitivo / Antipasti',
    'Serata / Dopocena',
    afterDinnerOccasion,
  ];

  static const int maxBottles = 10;

  static const String afterDinnerHint =
      'Es. Mostaccioli, panettone, cioccolato fondente, tiramisù, oppure '
      'lascia vuoto per solo digestivo...';

  static const String menuHint =
      'Es. Antipasto di mare, pasta al ragù, pizza, hamburger, curry...';

  static const List<String> quickTags = [
    'Terra',
    'Mare',
    'Misto',
    'Pizza',
    'Hamburger',
    'Grigliata',
    'Aperitivo',
    'Sushi',
    'Indiano',
    'Vegetariano',
    'Formaggi & Salumi',
    'Dolci',
  ];

  static const List<String> loadingPhrases = [
    'Analizzo i sapori del menù...',
    'Confronto le proposte migliori...',
    'Scelgo calice e temperatura ideale...',
  ];
}
