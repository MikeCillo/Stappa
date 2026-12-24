/// Ricerca, filtri e ordinamento della dispensa.
library;

import 'bottle.dart';

enum CellarSort {
  recent('Recenti', ascendingByDefault: false),
  abv('Gradazione', ascendingByDefault: false),
  quantity('Quantità', ascendingByDefault: false),
  region('Località', ascendingByDefault: true),
  type('Tipologia', ascendingByDefault: true),
  name('Nome', ascendingByDefault: true);

  final String label;
  final bool ascendingByDefault;
  const CellarSort(this.label, {required this.ascendingByDefault});
}

/// Bottiglie che rispettano ricerca e categoria.
List<Bottle> searchCellar(
  List<Bottle> cellar, {
  String query = '',
  BottleCategory? category,
}) {
  final q = query.trim().toLowerCase();
  return cellar
      .where((b) => category == null || b.category == category)
      .where(
        (b) => [
          b.name,
          b.region,
          b.denomination,
          b.subtype ?? '',
          b.details?.grapesOrIngredients ?? '',
        ].join(' ').toLowerCase().contains(q),
      )
      .toList();
}

/// Sottotipi presenti, senza doppioni di maiuscole, in ordine alfabetico.
List<String> subtypesOf(List<Bottle> bottles) {
  final found = <String, String>{};
  for (final b in bottles) {
    final s = b.subtype;
    if (s != null) found.putIfAbsent(s.toLowerCase(), () => s);
  }
  return found.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}

/// Ordina [bottles], date nell'ordine della dispensa (le più recenti prima).
/// Chi non ha il dato richiesto resta in fondo in entrambe le direzioni.
List<Bottle> sortCellar(List<Bottle> bottles, CellarSort sort, bool ascending) {
  if (sort == CellarSort.recent) {
    return ascending ? bottles.reversed.toList() : [...bottles];
  }
  String lower(String? s) => (s ?? '').trim().toLowerCase();
  bool missing(Bottle b) => switch (sort) {
    CellarSort.abv => b.abv == null,
    CellarSort.region => b.region.trim().isEmpty,
    _ => false,
  };
  int compare(Bottle a, Bottle b) => switch (sort) {
    CellarSort.abv => a.abv!.compareTo(b.abv!),
    CellarSort.quantity => a.quantity.compareTo(b.quantity),
    CellarSort.region => lower(a.region).compareTo(lower(b.region)),
    CellarSort.type =>
      a.category != b.category
          ? a.category.index.compareTo(b.category.index)
          : lower(a.subtype).compareTo(lower(b.subtype)),
    _ => lower(a.name).compareTo(lower(b.name)),
  };
  final known = bottles.where((b) => !missing(b)).toList()
    ..sort((a, b) {
      final c = compare(a, b);
      // A parità si va per nome, sempre A–Z.
      if (c == 0) return lower(a.name).compareTo(lower(b.name));
      return ascending ? c : -c;
    });
  return [...known, ...bottles.where(missing)];
}
