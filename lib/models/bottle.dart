import 'dart:convert';

enum BeverageType {
  wine,
  beer;

  String get label => this == wine ? 'Vino' : 'Birra';

  static BeverageType parse(Object? v) {
    final s = (v ?? '').toString().toLowerCase();
    if (s.contains('beer') || s.contains('birra')) return beer;
    return wine;
  }
}

/// Categoria di una bottiglia in dispensa.
enum BottleCategory {
  wine('Vino', 'Vini', 'Vino', ['Bianco', 'Rosso', 'Rosato', 'Orange']),
  beer('Birra', 'Birre', 'Birra', ['Chiara', 'Ambrata', 'Scura']),
  sparkling('Spumante / Champagne', 'Bollicine', 'Bollicine',
      ['Brut / Pas Dosé', 'Extra Dry', 'Rosé']),
  amaro('Amaro / Liquore', 'Amari', 'Amaro', ['Erboristico', 'Agrumato']),
  spirit('Distillato', 'Distillati', 'Distillato',
      ['Grappa', 'Rum', 'Whisky', 'Gin', 'Vodka']),
  aperitivo('Spritz / Aperitivo', 'Aperitivi', 'Aperitivo',
      ['Bitter', 'Vermouth']);

  final String label;
  final String filterLabel;

  /// Etichetta breve per i badge.
  final String shortLabel;

  /// Sottotipi / colori suggeriti.
  final List<String> subtypes;
  const BottleCategory(
      this.label, this.filterLabel, this.shortLabel, this.subtypes);

  static BottleCategory parse(Object? v) {
    final s = (v ?? '').toString().trim().toLowerCase();
    bool has(List<String> words) => words.any(s.contains);
    if (has(['beer', 'birra'])) return beer;
    if (has(['sparkling', 'champagne', 'bollicin', 'spumante'])) {
      return sparkling;
    }
    // "rum" e "gin" solo per intero: compaiono dentro altre parole.
    if (s == 'rum' ||
        s == 'gin' ||
        has(['spirit', 'distillat', 'grappa', 'whisk', 'vodka'])) {
      return spirit;
    }
    if (has(['aperitiv', 'spritz', 'vermouth', 'bitter', 'cocktail'])) {
      return aperitivo;
    }
    if (has(['amaro', 'liquor', 'liqueur', 'digestiv'])) return amaro;
    return wine;
  }
}

/// Sottotipo / colore ripulito ("rosso " → "Rosso"); null se vuoto.
String? cleanSubtype(Object? v) {
  final s = (v ?? '').toString().trim();
  if (s.isEmpty || s.toLowerCase() == 'null') return null;
  return '${s[0].toUpperCase()}${s.substring(1)}';
}

String _text(Object? v) => (v ?? '').toString().trim();

/// Gradazione da numero o testo, con virgola o punto; null se non leggibile.
/// Di un intervallo ("11,5-12,5% vol") vale il massimo.
double? parseAbv(Object? v) {
  bool valid(double n) => n >= 0 && n <= 75;
  if (v is num) return valid(v.toDouble()) ? v.toDouble() : null;
  final text = '${v ?? ''}'.replaceAll(',', '.');
  const number = r'(\d+(?:\.\d+)?)';
  // Contano gli estremi degli intervalli e i numeri seguiti da % o °, così
  // annate e formati ("2019", "33 cl") non passano per gradazioni.
  final found = [
    for (final m in RegExp('$number\\s*(?:[%°]\\s*(?:vol\\.?)?)?\\s*'
            '(?:[-–—/]|\\ba\\b)\\s*$number')
        .allMatches(text)) ...[m[1]!, m[2]!],
    for (final m in RegExp('$number\\s*[%°]').allMatches(text)) m[1]!,
  ];
  if (found.isEmpty) {
    final first = RegExp(number).firstMatch(text);
    if (first != null) found.add(first[1]!);
  }
  final values = found.map(double.parse).where(valid);
  return values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
}

/// 12.5 → "12,5"
String abvNumber(double v) =>
    (v == v.roundToDouble() ? '${v.round()}' : '$v').replaceAll('.', ',');

/// 12.5 → "12,5% vol"; stringa vuota se manca.
String formatAbv(double? v) => v == null ? '' : '${abvNumber(v)}% vol';

/// Scheda sommelier di una bottiglia, salvata insieme a lei.
class BottleDetails {
  final String description;
  final String grapesOrIngredients; // uve oppure stile, malti e luppoli
  final String servingTemp;
  final String glassType;
  final String glassReason;
  final List<String> pairings;

  /// Gradazione stimata dall'AI: viene copiata sulla bottiglia se manca.
  final double? abv;

  /// Colore o sottotipo stimato dall'AI: copiato sulla bottiglia se manca.
  final String? subtype;

  const BottleDetails({
    this.description = '',
    this.grapesOrIngredients = '',
    this.servingTemp = '',
    this.glassType = '',
    this.glassReason = '',
    this.pairings = const [],
    this.abv,
    this.subtype,
  });

  bool get isEmpty =>
      description.isEmpty &&
      grapesOrIngredients.isEmpty &&
      servingTemp.isEmpty &&
      glassType.isEmpty &&
      pairings.isEmpty;

  /// Restituisce null se non c'è nulla di utilizzabile. Non lancia mai.
  static BottleDetails? tryParse(Object? j) {
    if (j is! Map) return null;
    final list = j['pairings'];
    final d = BottleDetails(
      description: _text(j['description']),
      grapesOrIngredients: _text(j['grapesOrIngredients']),
      servingTemp: _text(j['servingTemp']),
      glassType: _text(j['glassType']),
      glassReason: _text(j['glassReason']),
      pairings: list is List
          ? list.map(_text).where((e) => e.isNotEmpty).toList()
          : const [],
      abv: parseAbv(j['abv']),
      subtype: cleanSubtype(j['subtype']),
    );
    return d.isEmpty ? null : d;
  }

  Map<String, dynamic> toJson() => {
        'description': description,
        'grapesOrIngredients': grapesOrIngredients,
        'servingTemp': servingTemp,
        'glassType': glassType,
        'glassReason': glassReason,
        'pairings': pairings,
        if (abv != null) 'abv': abv,
        if (subtype != null) 'subtype': subtype,
      };
}

class Bottle {
  final String id;
  final String name;
  final BottleCategory category;
  final String denomination; // Denominazione / Stile
  final String region;
  final String vintage; // Annata
  final int quantity;
  final String notes;
  final BottleDetails? details;
  final double? abv; // % vol
  final String? subtype; // colore o sottotipo

  const Bottle({
    required this.id,
    required this.name,
    required this.category,
    this.denomination = '',
    this.region = '',
    this.vintage = '',
    this.quantity = 1,
    this.notes = '',
    this.details,
    this.abv,
    this.subtype,
  });

  /// Vino (bollicine comprese) oppure birra.
  BeverageType get type =>
      category == BottleCategory.beer ? BeverageType.beer : BeverageType.wine;

  /// Cambia quando cambiano i dati da cui dipende la scheda sommelier.
  String get identityKey => [category.name, name, denomination, region, vintage]
      .map((e) => e.trim().toLowerCase())
      .join('|');

  Bottle copyWith(
          {int? quantity,
          String? notes,
          BottleDetails? details,
          double? abv,
          String? subtype}) =>
      Bottle(
        id: id,
        name: name,
        category: category,
        denomination: denomination,
        region: region,
        vintage: vintage,
        quantity: quantity ?? this.quantity,
        notes: notes ?? this.notes,
        details: details ?? this.details,
        abv: abv ?? this.abv,
        subtype: subtype ?? this.subtype,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name, // mantenuto per compatibilità
        'category': category.name,
        'denomination': denomination,
        'region': region,
        'vintage': vintage,
        'quantity': quantity,
        'notes': notes,
        if (abv != null) 'abv': abv,
        if (subtype != null) 'subtype': subtype,
        if (details != null) 'details': details!.toJson(),
      };

  factory Bottle.fromJson(Map<String, dynamic> j) => Bottle(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString())
            .toString(),
        name: (j['name'] ?? '').toString(),
        category: BottleCategory.parse(j['category'] ?? j['type']),
        denomination: (j['denomination'] ?? '').toString(),
        region: (j['region'] ?? '').toString(),
        vintage: (j['vintage'] ?? '').toString(),
        quantity: (j['quantity'] is num) ? (j['quantity'] as num).toInt() : 1,
        notes: (j['notes'] ?? '').toString(),
        details: BottleDetails.tryParse(j['details']),
        abv: parseAbv(j['abv']),
        subtype: cleanSubtype(j['subtype']),
      );

  static String encodeList(List<Bottle> list) =>
      jsonEncode(list.map((b) => b.toJson()).toList());

  static List<Bottle> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final d = jsonDecode(raw);
      if (d is! List) return [];
      return d
          .whereType<Map>()
          .map((e) => Bottle.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }
}

/// Bozza di bottiglia prodotta dalla scansione etichetta (campi precompilati).
class BottleDraft {
  final String name;
  final BottleCategory category;
  final String denomination;
  final String region;
  final String vintage;
  final String notes;
  final BottleDetails? details;
  final double? abv;
  final String? subtype;

  const BottleDraft({
    this.name = '',
    this.category = BottleCategory.wine,
    this.denomination = '',
    this.region = '',
    this.vintage = '',
    this.notes = '',
    this.details,
    this.abv,
    this.subtype,
  });

  factory BottleDraft.fromJson(Map<String, dynamic> j) => BottleDraft(
        name: _text(j['name']),
        category: BottleCategory.parse(
            j['category'] ?? j['type'] ?? j['beverageType']),
        denomination: _text(j['denomination'] ?? j['style']),
        region: _text(j['region'] ?? j['origin']),
        vintage: _text(j['vintage']),
        notes: _text(j['notes']),
        details: BottleDetails.tryParse(j['details']),
        abv: parseAbv(j['abv']) ?? BottleDetails.tryParse(j['details'])?.abv,
        subtype: cleanSubtype(j['subtype']) ??
            BottleDetails.tryParse(j['details'])?.subtype,
      );

  /// La bottiglia che questa bozza diventerebbe senza modifiche.
  Bottle toBottle(String id) => Bottle(
        id: id,
        name: name,
        category: category,
        denomination: denomination,
        region: region,
        vintage: vintage,
        notes: notes,
        details: details,
        abv: abv,
        subtype: subtype,
      );
}
