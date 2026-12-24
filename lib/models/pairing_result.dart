import 'dart:convert';

import 'bottle.dart';
import 'cocktail_recipe.dart';
import 'pairing_request.dart';

export 'cocktail_recipe.dart';

/// Una proposta completa del sommelier.
class PairingOption {
  final BottleCategory beverageType;
  final String name;
  final String originOrStyle;
  final String abv; // es. "11,5% vol"
  final bool fromCellar;
  final String identikit;
  final String whyItWorks;
  final String glassType;
  final String glassReason;
  final String servingTemp;

  /// Presente solo negli abbinamenti salvati dalle versioni precedenti.
  final String alternative;

  final String? subtype; // colore o sottotipo
  final String grapesOrIngredients;

  /// Solo per cocktail e spritz.
  final CocktailRecipe? recipe;

  const PairingOption({
    required this.beverageType,
    required this.name,
    this.originOrStyle = '',
    this.abv = '',
    this.fromCellar = false,
    this.identikit = '',
    this.whyItWorks = '',
    this.glassType = '',
    this.glassReason = '',
    this.servingTemp = '',
    this.alternative = '',
    this.subtype,
    this.grapesOrIngredients = '',
    this.recipe,
  });

  factory PairingOption.fromJson(Map<String, dynamic> j) {
    String s(String k) => (j[k] ?? '').toString().trim();
    // Un numero nudo ("12.5") diventa "12,5% vol"; il resto resta com'è.
    var abv = s('abv');
    if (RegExp(r'^\d+([.,]\d+)?\s*(%|°)?(\s*vol\.?)?$').hasMatch(abv)) {
      abv = formatAbv(parseAbv(abv));
    }
    return PairingOption(
      beverageType: BottleCategory.parse(j['beverageType']),
      name: s('name'),
      originOrStyle: s('originOrStyle'),
      abv: abv,
      fromCellar: j['fromCellar'] == true || j['fromCellar'] == 'true',
      identikit: s('identikit'),
      whyItWorks: s('whyItWorks'),
      glassType: s('glassType'),
      glassReason: s('glassReason'),
      servingTemp: s('servingTemp'),
      alternative: s('alternative'),
      subtype: cleanSubtype(j['subtype']),
      grapesOrIngredients: s('grapesOrIngredients'),
      recipe: CocktailRecipe.tryParse(j['recipe']),
    );
  }

  Map<String, dynamic> toJson() => {
        'beverageType': beverageType.name,
        'name': name,
        'originOrStyle': originOrStyle,
        'abv': abv,
        'fromCellar': fromCellar,
        'identikit': identikit,
        'whyItWorks': whyItWorks,
        'glassType': glassType,
        'glassReason': glassReason,
        'servingTemp': servingTemp,
        if (alternative.isNotEmpty) 'alternative': alternative,
        if (subtype != null) 'subtype': subtype,
        if (grapesOrIngredients.isNotEmpty)
          'grapesOrIngredients': grapesOrIngredients,
        if (recipe != null) 'recipe': recipe!.toJson(),
      };
}

/// Una portata (o "Tutto pasto") con le sue proposte, in ordine di preferenza.
class PairingCourse {
  final String course;
  final List<PairingOption> options;
  const PairingCourse({required this.course, required this.options});

  bool get isAfterDinner => course.toLowerCase().contains('fine pasto');

  Map<String, dynamic> toJson() => {
        'course': course,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

/// Il sommelier non ha trovato nulla che rispetti i vincoli: [message] spiega.
class NoPairingException extends FormatException {
  const NoPairingException(super.message);
}

class PairingResult {
  static const maxOptions = 3;

  final String summary;
  final List<PairingCourse> courses;

  const PairingResult({required this.summary, required this.courses});

  Iterable<PairingOption> get allOptions => courses.expand((c) => c.options);

  /// Rimuove eventuali recinzioni markdown (```json ... ```) e testo attorno al JSON.
  static String cleanJson(String raw) {
    var t = raw.trim();
    t = t.replaceAll(RegExp(r'^```[a-zA-Z]*\s*'), '').replaceAll(RegExp(r'```\s*$'), '');
    t = t.replaceAll('`', '').trim();
    final start = t.indexOf('{');
    final end = t.lastIndexOf('}');
    if (start != -1 && end > start) t = t.substring(start, end + 1);
    return t;
  }

  /// Parsing resiliente di `courses → options` e del vecchio formato piatto
  /// `pairings`. Lancia [FormatException] se non c'è nulla di utilizzabile.
  factory PairingResult.parse(String raw) {
    final cleaned = cleanJson(raw);
    final dynamic d;
    try {
      d = jsonDecode(cleaned);
    } catch (_) {
      throw const FormatException('Risposta non in formato JSON valido');
    }
    if (d is! Map) throw const FormatException('Struttura JSON inattesa');

    Iterable<Map<String, dynamic>> maps(Object? v) => v is List
        ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e))
        : const [];
    List<PairingOption> options(Object? v) => maps(v)
        .map(PairingOption.fromJson)
        .where((o) => o.name.isNotEmpty)
        .take(maxOptions)
        .toList();
    String title(Map<String, dynamic> j) => (j['course'] ?? '').toString().trim();

    var courses = [
      for (final c in maps(d['courses']))
        PairingCourse(course: title(c), options: options(c['options'])),
    ];
    if (courses.isEmpty) {
      courses = [
        for (final p in maps(d['pairings']))
          PairingCourse(course: title(p), options: options([p])),
      ];
    }
    courses.removeWhere((c) => c.options.isEmpty);
    final summary = (d['summary'] ?? '').toString().trim();
    if (courses.isEmpty) {
      final declared = d['courses'];
      if (declared is List && declared.isEmpty && summary.isNotEmpty) {
        throw NoPairingException(summary);
      }
      throw const FormatException('Nessun abbinamento nella risposta');
    }
    return PairingResult(summary: summary, courses: courses);
  }

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'courses': courses.map((c) => c.toJson()).toList(),
      };
}

/// Abbinamento salvato nello storico.
class SavedPairing {
  final String id;
  final DateTime date;
  final PairingRequest request;
  final PairingResult result;

  const SavedPairing({
    required this.id,
    required this.date,
    required this.request,
    required this.result,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'request': request.toJson(),
        'result': result.toJson(),
      };

  factory SavedPairing.fromJson(Map<String, dynamic> j) => SavedPairing(
        id: j['id'].toString(),
        date: DateTime.tryParse('${j['date']}') ?? DateTime.now(),
        request: PairingRequest.fromJson(Map<String, dynamic>.from(j['request'])),
        result: PairingResult.parse(jsonEncode(j['result'])),
      );

  static List<SavedPairing> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final d = jsonDecode(raw);
      if (d is! List) return [];
      final out = <SavedPairing>[];
      for (final e in d) {
        try {
          out.add(SavedPairing.fromJson(Map<String, dynamic>.from(e as Map)));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static String encodeList(List<SavedPairing> l) =>
      jsonEncode(l.map((e) => e.toJson()).toList());
}
