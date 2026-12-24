import 'dart:convert';

import 'bottle.dart';
import 'pairing_result.dart';

/// Bottiglia salvata tra i preferiti, consultabile anche offline.
class FavoriteBottle {
  final String id;
  final String name;
  final BottleCategory beverageType;
  final String originOrStyle;
  final String abv;
  final String identikit;
  final String glassType;
  final String glassReason;
  final String servingTemp;
  final List<String> suggestedPairings;
  final String personalNote;
  final DateTime savedAt;
  final String? subtype;

  /// Menù, portata e motivazione della sessione in cui è stata salvata.
  final String? pairedMenu;
  final String? pairedCourse;
  final String? pairingReason;

  /// Piatti o menù che l'utente vuole ricordare con questa bottiglia.
  final List<String> savedDishes;
  final CocktailRecipe? recipe;

  const FavoriteBottle({
    required this.id,
    required this.name,
    required this.beverageType,
    required this.savedAt,
    this.originOrStyle = '',
    this.abv = '',
    this.identikit = '',
    this.glassType = '',
    this.glassReason = '',
    this.servingTemp = '',
    this.suggestedPairings = const [],
    this.personalNote = '',
    this.subtype,
    this.pairedMenu,
    this.pairedCourse,
    this.pairingReason,
    this.savedDishes = const [],
    this.recipe,
  });

  static String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// Chiave di deduplica: stesso nome e stessa categoria.
  static String keyOf(String name, BottleCategory type) =>
      '${type.name}|${name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}';

  String get key => keyOf(name, beverageType);

  /// Le intestazioni generiche non sono piatti da ricordare.
  static const genericCourses = [
    '',
    'Tutto pasto',
    'Scelta dallo scaffale',
  ];

  static String? _opt(Object? v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? null : s;
  }

  factory FavoriteBottle.fromOption(PairingOption o,
      {String course = '', String menu = ''}) {
    final specific = !genericCourses.contains(course);
    return FavoriteBottle(
      id: _newId(),
      name: o.name,
      beverageType: o.beverageType,
      originOrStyle: o.originOrStyle,
      abv: o.abv,
      identikit: o.identikit,
      glassType: o.glassType,
      glassReason: o.glassReason,
      servingTemp: o.servingTemp,
      // "Fine Pasto" è un momento, non un piatto.
      suggestedPairings: [
        if (specific && course.toLowerCase() != 'fine pasto') course
      ],
      savedAt: DateTime.now(),
      subtype: o.subtype,
      pairedMenu: _opt(menu),
      pairedCourse: specific ? course : null,
      pairingReason: _opt(o.whyItWorks),
      recipe: o.recipe,
    );
  }

  factory FavoriteBottle.fromBottle(Bottle b) {
    final d = b.details;
    return FavoriteBottle(
      id: _newId(),
      name: b.name,
      beverageType: b.category,
      originOrStyle:
          [b.denomination, b.region].where((e) => e.isNotEmpty).join(', '),
      abv: formatAbv(b.abv),
      identikit: d?.description ?? '',
      glassType: d?.glassType ?? '',
      glassReason: d?.glassReason ?? '',
      servingTemp: d?.servingTemp ?? '',
      suggestedPairings: d?.pairings ?? const [],
      savedAt: DateTime.now(),
      subtype: b.subtype,
    );
  }

  /// Copia in dispensa di questo preferito.
  Bottle toBottle(String id, {int quantity = 1}) {
    final beer = beverageType == BottleCategory.beer;
    final value = parseAbv(abv);
    final details = BottleDetails(
      description: identikit,
      glassType: glassType,
      glassReason: glassReason,
      servingTemp: servingTemp,
      pairings: {...suggestedPairings, ...savedDishes}.toList(),
    );
    return Bottle(
      id: id,
      name: name,
      category: beverageType,
      denomination: beer ? originOrStyle : '',
      region: beer ? '' : originOrStyle,
      notes: personalNote,
      quantity: quantity,
      subtype: subtype,
      abv: value,
      details: details.isEmpty ? null : details,
    );
  }

  FavoriteBottle withNote(String note) => _copy(personalNote: note);

  FavoriteBottle withDishes(List<String> dishes) => _copy(savedDishes: dishes);

  FavoriteBottle _copy({String? personalNote, List<String>? savedDishes}) =>
      FavoriteBottle(
        id: id,
        name: name,
        beverageType: beverageType,
        originOrStyle: originOrStyle,
        abv: abv,
        identikit: identikit,
        glassType: glassType,
        glassReason: glassReason,
        servingTemp: servingTemp,
        suggestedPairings: suggestedPairings,
        personalNote: personalNote ?? this.personalNote,
        savedAt: savedAt,
        subtype: subtype,
        pairedMenu: pairedMenu,
        pairedCourse: pairedCourse,
        pairingReason: pairingReason,
        savedDishes: savedDishes ?? this.savedDishes,
        recipe: recipe,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'beverageType': beverageType.name,
        'originOrStyle': originOrStyle,
        'abv': abv,
        'identikit': identikit,
        'glassType': glassType,
        'glassReason': glassReason,
        'servingTemp': servingTemp,
        'suggestedPairings': suggestedPairings,
        'personalNote': personalNote,
        'savedAt': savedAt.toIso8601String(),
        if (subtype != null) 'subtype': subtype,
        if (pairedMenu != null) 'pairedMenu': pairedMenu,
        if (pairedCourse != null) 'pairedCourse': pairedCourse,
        if (pairingReason != null) 'pairingReason': pairingReason,
        if (savedDishes.isNotEmpty) 'savedDishes': savedDishes,
        if (recipe != null) 'recipe': recipe!.toJson(),
      };

  factory FavoriteBottle.fromJson(Map<String, dynamic> j) {
    String s(String k) => (j[k] ?? '').toString();
    final list = j['suggestedPairings'];
    final dishes = j['savedDishes'];
    return FavoriteBottle(
      id: s('id').isEmpty ? _newId() : s('id'),
      name: s('name'),
      beverageType: BottleCategory.parse(j['beverageType']),
      originOrStyle: s('originOrStyle'),
      abv: s('abv'),
      identikit: s('identikit'),
      glassType: s('glassType'),
      glassReason: s('glassReason'),
      servingTemp: s('servingTemp'),
      suggestedPairings:
          list is List ? list.map((e) => e.toString()).toList() : const [],
      personalNote: s('personalNote'),
      savedAt: DateTime.tryParse(s('savedAt')) ?? DateTime.now(),
      subtype: cleanSubtype(j['subtype']),
      pairedMenu: _opt(j['pairedMenu']),
      pairedCourse: _opt(j['pairedCourse']),
      pairingReason: _opt(j['pairingReason']),
      savedDishes: dishes is List
          ? dishes.map((e) => e.toString()).toList()
          : const [],
      recipe: CocktailRecipe.tryParse(j['recipe']),
    );
  }

  /// Scarta le voci illeggibili e i doppioni senza perdere le altre.
  static List<FavoriteBottle> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final d = jsonDecode(raw);
      if (d is! List) return [];
      final seen = <String>{};
      final out = <FavoriteBottle>[];
      for (final e in d.whereType<Map>()) {
        try {
          final f = FavoriteBottle.fromJson(Map<String, dynamic>.from(e));
          if (f.name.trim().isNotEmpty && seen.add(f.key)) out.add(f);
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static String encodeList(List<FavoriteBottle> l) =>
      jsonEncode(l.map((e) => e.toJson()).toList());
}
