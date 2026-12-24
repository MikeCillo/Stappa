import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../models/pairing_result.dart';
import 'app_sheet.dart';
import 'category_style.dart';
import 'filter_chips.dart';
import 'keyboard.dart';

String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

/// Bottiglia da mettere in dispensa a partire da una proposta, con la scheda
/// già compilata: si consulta offline senza altre chiamate.
Bottle bottleFromOption(PairingOption o, {String dish = ''}) {
  final beer = o.beverageType == BottleCategory.beer;
  final abv = parseAbv(o.abv);
  final details = BottleDetails(
    description: o.identikit,
    grapesOrIngredients: o.grapesOrIngredients,
    servingTemp: o.servingTemp,
    glassType: o.glassType,
    glassReason: o.glassReason,
    pairings: [if (dish.trim().isNotEmpty) dish.trim()],
    abv: abv,
    subtype: o.subtype,
  );
  return Bottle(
    id: _newId(),
    name: o.name,
    category: o.beverageType,
    denomination: beer ? o.originOrStyle : '',
    region: beer ? '' : o.originOrStyle,
    abv: abv,
    subtype: o.subtype,
    details: details.isEmpty ? null : details,
  );
}

/// La bottiglia principale di un cocktail (il drink in sé non si conserva).
Bottle baseBottle(CocktailRecipe recipe) {
  final name = recipe.baseSpirit;
  final lower = name.toLowerCase();
  var category = BottleCategory.parse(name);
  if (category == BottleCategory.wine) {
    bool has(List<String> words) => words.any(lower.contains);
    category = has(['aperol', 'campari', 'select', 'cynar'])
        ? BottleCategory.aperitivo
        : has(['prosecco'])
        ? BottleCategory.sparkling
        : BottleCategory.spirit;
  }
  return Bottle(
    id: _newId(),
    name: name,
    category: category,
    subtype: category.subtypes
        .where((s) => s.toLowerCase() == lower)
        .firstOrNull,
  );
}

Bottle bottleFromFavorite(FavoriteBottle f) =>
    f.recipe != null ? baseBottle(f.recipe!) : f.toBottle(_newId());

/// Mini foglio "+ In Dispensa": quantità acquistate e nota.
Future<void> showAddToCellarSheet(BuildContext context, Bottle bottle) {
  final messenger = ScaffoldMessenger.of(context);
  return showAppSheet(
    context,
    title: 'Bottiglie acquistate',
    builder: (_) => _AddToCellar(bottle: bottle, messenger: messenger),
  );
}

class _AddToCellar extends StatefulWidget {
  final Bottle bottle;
  final ScaffoldMessengerState messenger;
  const _AddToCellar({required this.bottle, required this.messenger});

  @override
  State<_AddToCellar> createState() => _AddToCellarState();
}

class _AddToCellarState extends State<_AddToCellar> {
  final _note = TextEditingController();
  int _qty = 1;
  bool _merge = true;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save(AppState state, Bottle? existing) {
    if (_saving) return;
    _saving = true;
    final note = _note.text.trim();
    final b = widget.bottle;
    state.addToCellar(
      b.copyWith(
        quantity: _qty,
        notes: [b.notes, note].where((e) => e.isNotEmpty).join(' · '),
      ),
      mergeInto: _merge ? existing?.id : null,
    );
    final added = context
        .tr('“{name}” in dispensa (+{n})', {'name': b.name, 'n': _qty});
    Navigator.of(context).pop();
    widget.messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(added)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final b = widget.bottle;
    // Durante il salvataggio la voce nuova risulterebbe "già presente".
    final existing = _saving ? null : state.matchInCellar(b);
    final origin = [b.denomination, b.region].where((e) => e.isNotEmpty);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.name, style: serif(size: 20, weight: FontWeight.w700)),
          if (origin.isNotEmpty)
            Text(
              origin.join(' · '),
              style: sans(size: 13, color: context.colors.textSecondary),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              TypeBadge(
                label: context.tr(b.category.label),
                color: categoryColor(context, b.category),
              ),
              if (b.subtype != null)
                TypeBadge(label: context.tr(b.subtype!), color: context.colors.textSecondary),
              if (b.abv != null) AbvBadge(formatAbv(b.abv)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Quantità acquistate'),
                  style: sans(weight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: context.tr('Meno'),
                onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$_qty', style: sans(size: 17, weight: FontWeight.w700)),
              IconButton(
                tooltip: context.tr('Più'),
                onPressed: () => setState(() => _qty++),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            onTapOutside: dismissOnTapOutside,
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              isDense: true,
              labelText: context.tr('Nota (opzionale)'),
              hintText: context.tr('es. pagata 14 €, annata 2021'),
            ),
          ),
          if (existing != null) ...[
            const SizedBox(height: 14),
            Text(
              context.tr(
                  'Ne hai già {n} in dispensa', {'n': existing.quantity}),
              style: sans(size: 13, weight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoicePill(
                  label: context.tr('Somma la quantità'),
                  selected: _merge,
                  onTap: () => setState(() => _merge = true),
                ),
                ChoicePill(
                  label: context.tr('Nuova voce'),
                  selected: !_merge,
                  onTap: () => setState(() => _merge = false),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _save(state, existing),
            icon: const Icon(Icons.add, size: 20),
            label: Text(context.tr('Aggiungi in Dispensa')),
          ),
        ],
      ),
    );
  }
}
