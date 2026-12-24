/// Ricetta di un cocktail o di uno spritz.
class CocktailRecipe {
  final List<String> ingredients; // con le dosi: "45 ml Gin"
  final String preparation;
  final String garnish;

  /// Bottiglia principale, l'unica che ha senso tenere in dispensa.
  final String baseSpirit;

  const CocktailRecipe({
    this.ingredients = const [],
    this.preparation = '',
    this.garnish = '',
    this.baseSpirit = '',
  });

  /// Restituisce null se non c'è una ricetta utilizzabile. Non lancia mai.
  static CocktailRecipe? tryParse(Object? j) {
    if (j is! Map) return null;
    String text(Object? v) {
      final s = (v is List ? v.join(' ') : '${v ?? ''}').trim();
      return s.toLowerCase() == 'null' ? '' : s;
    }

    // Accetta anche oggetti {"amount": "45 ml", "name": "Gin"}.
    String ingredient(Object? v) => v is Map
        ? [
            v['amount'] ?? v['quantity'] ?? v['dose'],
            v['name'] ?? v['ingredient'],
          ].map(text).where((e) => e.isNotEmpty).join(' ')
        : text(v);

    final raw = j['ingredients'];
    final list = raw is List
        ? raw
        : raw is String
        ? raw.split(RegExp(r'[\n;]'))
        : const [];
    final ingredients = list
        .map(ingredient)
        .where((e) => e.isNotEmpty)
        .toList();
    final preparation = text(j['preparation']);
    if (ingredients.isEmpty && preparation.isEmpty) return null;
    return CocktailRecipe(
      ingredients: ingredients,
      preparation: preparation,
      garnish: text(j['garnish']),
      baseSpirit: text(j['baseSpirit']),
    );
  }

  Map<String, dynamic> toJson() => {
    'ingredients': ingredients,
    'preparation': preparation,
    'garnish': garnish,
    if (baseSpirit.isNotEmpty) 'baseSpirit': baseSpirit,
  };
}
