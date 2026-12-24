/// Testi derivati dai risultati: lettura vocale e riepilogo da condividere.
library;

import '../l10n/app_strings.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../models/pairing_request.dart';
import '../models/pairing_result.dart';

/// Rende pronunciabili intervalli, gradi e separatori.
String _spoken(Iterable<String> parts, AppStrings tr) => parts
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .map((p) => RegExp(r'[.!?]$').hasMatch(p) ? p : '$p.')
    .join(' ')
    .replaceAllMapped(RegExp(r'(\d)\s*[–-]\s*(\d)'), (m) => '${m[1]} ${tr('a')} ${m[2]}')
    .replaceAll('°C', tr('gradi'))
    .replaceAll('·', ',');

/// Frasi della ricetta, per la lettura vocale.
List<String> _spokenRecipe(CocktailRecipe? r, AppStrings tr) => [
      if (r != null) ...[
        if (r.ingredients.isNotEmpty)
          '${tr('Ingredienti')}: ${r.ingredients.join(', ')}',
        if (r.preparation.isNotEmpty)
          '${tr('Preparazione')}: ${r.preparation}',
        if (r.garnish.isNotEmpty) '${tr('Guarnizione')}: ${r.garnish}',
      ],
    ];

String speechForOption(PairingOption o,
    {String course = '', int? rank, AppLanguage language = AppLanguage.it}) {
  final tr = AppStrings(language);
  return _spoken([
    tr(course),
    if (rank != null)
      rank == 1 ? tr('Prima scelta') : tr('Opzione numero {n}', {'n': rank}),
    o.name,
    tr(o.originOrStyle),
    if (o.abv.isNotEmpty) '${tr('Gradazione')} ${o.abv}',
    o.identikit,
    if (o.whyItWorks.isNotEmpty) '${tr('Abbinamento')}: ${o.whyItWorks}',
    if (o.glassType.isNotEmpty) '${tr('Bicchiere')}: ${o.glassType}',
    o.glassReason,
    if (o.servingTemp.isNotEmpty) '${tr('Temperatura')}: ${o.servingTemp}',
    ..._spokenRecipe(o.recipe, tr),
  ], tr);
}

String speechForResult(PairingResult r,
        {AppLanguage language = AppLanguage.it}) =>
    [
      _spoken([r.summary], AppStrings(language)),
      for (final c in r.courses)
        for (final (i, o) in c.options.indexed)
          speechForOption(o,
              course: i == 0 ? c.course : '',
              rank: c.options.length > 1 ? i + 1 : null,
              language: language),
    ].where((e) => e.isNotEmpty).join('\n');

String speechForFavorite(FavoriteBottle f,
    {AppLanguage language = AppLanguage.it}) {
  final tr = AppStrings(language);
  return _spoken([
    f.name,
    tr(f.beverageType.label),
    f.originOrStyle,
    if (f.abv.isNotEmpty) '${tr('Gradazione')} ${f.abv}',
    f.identikit,
    if (f.servingTemp.isNotEmpty)
      '${tr('Temperatura di servizio')}: ${f.servingTemp}',
    if (f.glassType.isNotEmpty) '${tr('Bicchiere')}: ${f.glassType}',
    f.glassReason,
    if (f.suggestedPairings.isNotEmpty)
      '${tr('Da abbinare con')}: ${f.suggestedPairings.join(', ')}',
    if (f.pairedMenu != null) '${tr('Abbinato a')}: ${f.pairedMenu}',
    f.pairingReason ?? '',
    if (f.savedDishes.isNotEmpty)
      '${tr('Piatti da ricordare')}: ${f.savedDishes.join(', ')}',
    ..._spokenRecipe(f.recipe, tr),
    if (f.personalNote.isNotEmpty) '${tr('La tua nota')}: ${f.personalNote}',
  ], tr);
}

String speechForBottle(Bottle b, {AppLanguage language = AppLanguage.it}) {
  final tr = AppStrings(language);
  final d = b.details;
  return _spoken([
    b.name,
    tr(b.category.label),
    tr(b.subtype ?? ''),
    b.denomination,
    b.region,
    if (b.vintage.isNotEmpty) '${tr('Annata')} ${b.vintage}',
    if (b.abv != null) '${tr('Gradazione')} ${formatAbv(b.abv)}',
    b.quantity == 1
        ? tr('Una bottiglia in dispensa')
        : tr('{n} bottiglie in dispensa', {'n': b.quantity}),
    if (b.notes.isNotEmpty) '${tr('Note')}: ${b.notes}',
    if (d != null) ...[
      d.description,
      if (d.grapesOrIngredients.isNotEmpty)
        '${tr(grapesLabel(b))}: ${d.grapesOrIngredients}',
      if (d.servingTemp.isNotEmpty)
        '${tr('Temperatura di servizio')}: ${d.servingTemp}',
      if (d.glassType.isNotEmpty) '${tr('Bicchiere')}: ${d.glassType}',
      d.glassReason,
      if (d.pairings.isNotEmpty)
        '${tr('Da abbinare con')}: ${d.pairings.join(', ')}',
    ],
  ], tr);
}

String grapesLabel(Bottle b) => switch (b.category) {
      BottleCategory.beer => 'Stile, malti e luppoli',
      BottleCategory.wine || BottleCategory.sparkling => 'Uva e vitigni',
      _ => 'Ingredienti e botaniche',
    };

/// Riepilogo con la formattazione di WhatsApp (*grassetto*, _corsivo_).
String shareText(PairingRequest request, PairingResult result,
    {AppLanguage language = AppLanguage.it}) {
  final tr = AppStrings(language);
  final b = StringBuffer('🍾 *Stappa! – ${tr('cosa stappiamo')}*\n');
  final context = [
    if (request.menu.isNotEmpty) request.menu,
    if (request.tags.isNotEmpty) request.tags.map(tr.call).join(', '),
    if (request.afterDinner && request.dessertText.isNotEmpty)
      '${tr('Fine pasto')}: ${request.dessertText}',
  ].join(' · ');
  if (context.isNotEmpty) b.writeln('_${context.replaceAll('\n', ' ')}_');
  for (final c in result.courses) {
    b.writeln();
    if (c.course.isNotEmpty) b.writeln('*${tr(c.course).toUpperCase()}*');
    for (final (i, o) in c.options.indexed) {
      if (i > 0) b.writeln();
      final rank = c.options.length > 1 ? '${i + 1}. ' : '';
      final emoji = switch (o.beverageType) {
        BottleCategory.beer => '🍺',
        BottleCategory.sparkling => '🥂',
        BottleCategory.wine => '🍷',
        BottleCategory.amaro => '🌿',
        BottleCategory.spirit => '🥃',
        BottleCategory.aperitivo => '🍹',
      };
      b.writeln('$rank$emoji *${o.name}*'
          '${o.originOrStyle.isEmpty ? '' : ' (${o.originOrStyle})'}'
          '${o.abv.isEmpty ? '' : ' · ${o.abv}'}');
      if (o.servingTemp.isNotEmpty) b.writeln('🌡️ ${o.servingTemp}');
      if (o.glassType.isNotEmpty) b.writeln('🍸 ${o.glassType}');
      if (o.whyItWorks.isNotEmpty) b.writeln('✅ ${o.whyItWorks}');
      final recipe = o.recipe;
      if (recipe != null) {
        b.writeln('_${tr('Ricetta & Preparazione')}_');
        for (final ingredient in recipe.ingredients) {
          b.writeln('• $ingredient');
        }
        if (recipe.preparation.isNotEmpty) b.writeln(recipe.preparation);
        if (recipe.garnish.isNotEmpty) {
          b.writeln('${tr('Guarnizione')}: ${recipe.garnish}');
        }
      }
    }
  }
  return b.toString().trim();
}
