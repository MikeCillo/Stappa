/// Filtri di preferenza a multi-selezione. "Libero" = insieme vuoto.
abstract interface class FilterOption {
  String get label;
  String get promptText;
}

enum WineStyle implements FilterOption {
  still('Fermo (non frizzante)', 'fermo (non frizzante)'),
  sparkling('Frizzante / Bollicine', 'frizzante o spumante'),
  champagne('Champagne / Metodo Classico', 'Champagne o Metodo Classico'),
  dry('Secco', 'secco'),
  sweet('Dolce / Amabile', 'dolce o amabile'),
  light('Leggero', 'leggero'),
  bold('Strutturato', 'strutturato');

  @override
  final String label;
  @override
  final String promptText;
  const WineStyle(this.label, this.promptText);
}

enum WineColor implements FilterOption {
  white('Bianco', 'bianco'),
  red('Rosso', 'rosso'),
  rose('Rosato', 'rosato'),
  orange('Orange / Macerato', 'orange / macerato');

  @override
  final String label;
  @override
  final String promptText;
  const WineColor(this.label, this.promptText);
}

enum BeerStyle implements FilterOption {
  blonde('Chiara', 'chiara'),
  amber('Ambrata', 'ambrata'),
  dark('Scura', 'scura'),
  craft('Artigianale', 'artigianale'),
  lowBitter('Poco amara', 'poco amara'),
  hoppy('Luppolata / Amara', 'luppolata / amara'),
  light('Leggera', 'leggera'),
  bold('Strutturata', 'strutturata'),
  fruitySour('Fruttata / Acida', 'fruttata / acida'),
  glutenFree('Senza glutine', 'senza glutine');

  @override
  final String label;
  @override
  final String promptText;
  const BeerStyle(this.label, this.promptText);

  bool get isColor => this == blonde || this == amber || this == dark;
}

enum Dessert implements FilterOption {
  none('Nulla (solo digestivo)', 'niente, solo un digestivo'),
  chocolate('Cioccolato', 'cioccolato'),
  cream('Dolce alla crema', 'dolce alla crema'),
  dryPastry('Pasticceria secca', 'pasticceria secca'),
  leavened('Lievitati / Panettone', 'lievitati / panettone'),
  fruit('Frutta / Sorbetto', 'frutta / sorbetto'),
  cheese('Formaggi', 'formaggi');

  @override
  final String label;
  @override
  final String promptText;
  const Dessert(this.label, this.promptText);

  /// Nomi usati quando il Fine Pasto è l'occasione scelta in cima.
  String get directLabel => switch (this) {
        none => 'Solo digestivo',
        dryPastry => 'Mostaccioli / Pasticceria secca',
        _ => label,
      };
  String get directPromptText =>
      this == dryPastry ? 'mostaccioli / pasticceria secca' : promptText;
}

enum AfterDinnerType implements FilterOption {
  amaro('Amaro / Digestivo', 'amaro / digestivo'),
  cocktail('Cocktail', 'cocktail'),
  spirit('Distillato (Grappa, Rum, Whisky, Gin, Vodka)',
      'distillato (grappa, rum, whisky, gin, vodka)'),
  liqueur('Liquore / Crema', 'liquore / crema'),
  sweetWine('Vino dolce / Passito', 'vino dolce / passito'),
  spritz('Spritz / Aperitivo', 'spritz / aperitivo'),
  bubbles('Bollicine / Spumante / Champagne',
      'bollicine / spumante / champagne');

  @override
  final String label;
  @override
  final String promptText;
  const AfterDinnerType(this.label, this.promptText);
}

enum AfterDinnerStyle implements FilterOption {
  herbal('Erboristico / Amaricante', 'erboristico / amaricante'),
  citrus('Agrumato', 'agrumato'),
  soft('Dolce / Morbido', 'dolce / morbido'),
  dry('Secco / Deciso', 'secco / deciso'),
  spiced('Speziato', 'speziato'),
  fresh('Fresco / Leggero', 'fresco / leggero'),
  aged('Invecchiato / Barricato', 'invecchiato / barricato');

  @override
  final String label;
  @override
  final String promptText;
  const AfterDinnerStyle(this.label, this.promptText);
}

/// Sotto-filtri delle bollicine del Fine Pasto.
enum BubbleColor implements FilterOption {
  white('Bianco', 'bianco'),
  rose('Rosato', 'rosato');

  @override
  final String label;
  @override
  final String promptText;
  const BubbleColor(this.label, this.promptText);
}

enum BubbleStyle implements FilterOption {
  pasDose('Pas Dosé / Brut Nature', 'Pas Dosé / Brut Nature'),
  brut('Brut', 'Brut'),
  extraDry('Extra Dry', 'Extra Dry'),
  demiSec('Demi-Sec', 'Demi-Sec'),
  sweet('Dolce (Moscato / Asti)', 'dolce (Moscato / Asti)'),
  classico('Metodo Classico / Champagne', 'Metodo Classico o Champagne'),
  charmat('Metodo Charmat / Prosecco', 'Metodo Charmat o Prosecco');

  @override
  final String label;
  @override
  final String promptText;
  const BubbleStyle(this.label, this.promptText);

  /// Metodo di produzione; le altre voci sono dosaggi.
  bool get isMethod => this == classico || this == charmat;
}

/// Coppie di opzioni realmente opposte: non possono convivere.
const List<(FilterOption, FilterOption)> _opposites = [
  (WineStyle.still, WineStyle.sparkling),
  (WineStyle.still, WineStyle.champagne),
  (WineStyle.dry, WineStyle.sweet),
  (WineStyle.light, WineStyle.bold),
  (BeerStyle.lowBitter, BeerStyle.hoppy),
  (BeerStyle.light, BeerStyle.bold),
  (AfterDinnerStyle.soft, AfterDinnerStyle.dry),
  (BubbleStyle.pasDose, BubbleStyle.demiSec),
  (BubbleStyle.pasDose, BubbleStyle.sweet),
  (BubbleStyle.brut, BubbleStyle.demiSec),
  (BubbleStyle.brut, BubbleStyle.sweet),
  (BubbleStyle.classico, BubbleStyle.charmat),
];

bool areOpposite(FilterOption a, FilterOption b) =>
    // "Nulla" esclude qualsiasi cibo.
    (a is Dessert &&
        b is Dessert &&
        a != b &&
        (a == Dessert.none || b == Dessert.none)) ||
    _opposites.any((p) => (p.$1 == a && p.$2 == b) || (p.$1 == b && p.$2 == a));

/// Attiva/disattiva [value] e restituisce il nuovo insieme (vuoto = "Libero").
Set<T> toggleFilter<T extends FilterOption>(Set<T> current, T value) =>
    current.contains(value)
        ? current.where((e) => e != value).toSet()
        : {...current.where((e) => !areOpposite(e, value)), value};
