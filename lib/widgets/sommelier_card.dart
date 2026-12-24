import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/pairing_result.dart';
import 'category_style.dart';
import 'filter_chips.dart';

/// Scheda completa di una proposta.
class SommelierCard extends StatelessWidget {
  final PairingOption option;

  /// Posizione nella portata (1 = scelta principale).
  final int rank;

  /// La proposta deve reggere da sola tutto il pasto.
  final bool wholeMeal;
  final List<Widget> actions; // preferito e ascolto

  /// "+ In Dispensa", a sinistra nella barra azioni.
  final Widget? cellarAction;

  /// Limite scelto per questa categoria: se superato la card lo segnala.
  final double? maxAbv;
  const SommelierCard(
      {super.key,
      required this.option,
      this.rank = 1,
      this.wholeMeal = false,
      this.maxAbv,
      this.actions = const [],
      this.cellarAction});

  @override
  Widget build(BuildContext context) {
    final p = option;
    final color = categoryColor(context, p.beverageType);
    final first = rank == 1;
    final abv = parseAbv(p.abv);
    final overLimit = maxAbv != null && abv != null && abv > maxAbv!;
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: first ? color : context.colors.border, width: first ? 1.5 : 1),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          TypeBadge(
              label: first
                  ? context.tr('Scelta #1')
                  : context.tr('Opzione #{n}', {'n': rank}),
              color: color),
          TypeBadge(
              label: p.recipe != null &&
                      !p.name.toLowerCase().contains('spritz')
                  ? context.tr('Cocktail')
                  : context.tr(p.beverageType.shortLabel),
              color: color),
          if (p.subtype != null) TypeBadge(label: context.tr(p.subtype!), color: color),
          if (p.abv.isNotEmpty) AbvBadge(p.abv),
          if (p.fromCellar)
            TypeBadge(
                label: context.tr('Dalla tua dispensa'), color: context.colors.green, icon: Icons.home_outlined),
        ]),
        if (actions.isNotEmpty || cellarAction != null) ...[
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
                child: Align(
                    alignment: Alignment.centerLeft, child: cellarAction)),
            ...actions,
          ]),
        ],
        if (overLimit) ...[
          const SizedBox(height: 8),
          // Rosso se era richiesto l'analcolico, ambra negli altri casi.
          TypeBadge(
              label: context.tr(
                  'Oltre il limite di {abv}', {'abv': formatAbv(maxAbv)}),
              color: maxAbv! <= 0.5 ? context.colors.wine : context.colors.beer,
              icon: Icons.warning_amber_rounded),
        ],
        const SizedBox(height: 10),
        Text(p.name, style: serif(size: 22, weight: FontWeight.w700, height: 1.2)),
        if (p.originOrStyle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(context.tr(p.originOrStyle), style: sans(size: 13.5, color: context.colors.textSecondary)),
        ],
        if (p.identikit.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Section(context.tr('Identikit'), p.identikit),
        ],
        if (p.whyItWorks.isNotEmpty) ...[
          const SizedBox(height: 14),
          _Section(
              context.tr(
                  wholeMeal ? 'Come regge tutto il pasto' : 'Perché funziona'),
              p.whyItWorks),
        ],
        if (p.glassType.isNotEmpty || p.servingTemp.isNotEmpty) ...[
          const SizedBox(height: 16),
          ServiceBox(
              glassType: p.glassType,
              glassReason: p.glassReason,
              servingTemp: p.servingTemp),
        ],
        if (p.recipe != null) ...[
          const SizedBox(height: 16),
          RecipeBox(p.recipe!),
        ],
        if (p.alternative.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('🔄 ${context.tr('Alternativa facile da trovare')}: ${p.alternative}',
              style: sans(size: 13, color: context.colors.textSecondary)),
        ],
      ]),
    );
  }
}

/// Riquadro "Ricetta & Preparazione" di cocktail e spritz.
class RecipeBox extends StatelessWidget {
  final CocktailRecipe recipe;
  const RecipeBox(this.recipe, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.colors.background, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('🍹 Ricetta & Preparazione'), style: serif(size: 15)),
          if (recipe.ingredients.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final i in recipe.ingredients)
              Text('•  $i', style: sans(size: 13.5, weight: FontWeight.w600, height: 1.6)),
          ],
          if (recipe.preparation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(recipe.preparation, style: sans(size: 13.5, height: 1.5)),
          ],
          if (recipe.garnish.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${context.tr('Guarnizione')}: ${recipe.garnish}',
                style: sans(size: 12.5, color: context.colors.textSecondary)),
          ],
        ]),
      );
}

/// Riquadro "Servizio perfetto": bicchiere e temperatura.
class ServiceBox extends StatelessWidget {
  final String glassType, glassReason, servingTemp;
  const ServiceBox(
      {super.key,
      required this.glassType,
      required this.glassReason,
      required this.servingTemp});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.colors.background, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('Servizio perfetto'), style: serif(size: 15)),
          if (glassType.isNotEmpty) ...[
            const SizedBox(height: 10),
            _ServiceRow('🥂', glassType, glassReason),
          ],
          if (servingTemp.isNotEmpty) ...[
            const SizedBox(height: 10),
            _ServiceRow('🌡️', servingTemp, null),
          ],
        ]),
      );
}

class _Section extends StatelessWidget {
  final String title;
  final String body;
  const _Section(this.title, this.body);

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: sans(size: 12, weight: FontWeight.w800, color: context.colors.textSecondary)
                .copyWith(letterSpacing: 0.6)),
        const SizedBox(height: 4),
        Text(body, style: sans(size: 14, height: 1.5)),
      ]);
}

class _ServiceRow extends StatelessWidget {
  final String emoji;
  final String title;
  final String? sub;
  const _ServiceRow(this.emoji, this.title, this.sub);

  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(emoji, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: sans(size: 13.5, weight: FontWeight.w700)),
            if (sub != null && sub!.isNotEmpty)
              Text(sub!, style: sans(size: 12.5, color: context.colors.textSecondary, height: 1.4)),
          ]),
        ),
      ]);
}
