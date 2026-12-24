import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/filters.dart';
import '../models/shelf.dart';
import 'budget_picker.dart';
import 'filter_chips.dart';
import 'keyboard.dart';
import 'shelf_card.dart';
import 'territory_section.dart';

/// Stato del modulo "Fine Pasto" della Home.
class AfterDinnerDraft {
  bool enabled = false;
  final note = TextEditingController();
  final noteFocus = FocusNode();
  Set<Dessert> desserts = {};
  Set<AfterDinnerType> types = {};
  Set<AfterDinnerStyle> styles = {};
  double? maxAbv;
  Set<BubbleColor> bubbleColors = {};
  Set<BubbleStyle> bubbleStyles = {};
  double? maxPriceEur;

  /// Carta / scaffale del solo Fine Pasto.
  final shelf = ShelfDraft();
  bool filterTerritory = false;
  List<String> zones = [];

  void dispose() {
    note.dispose();
    noteFocus.dispose();
  }

  /// Scrivere o dettare un piatto esclude "Nulla".
  void dropNoneIfTyped() {
    if (note.text.isNotEmpty) desserts = {...desserts}..remove(Dessert.none);
  }

  void toggleDessert(Dessert d) {
    desserts = toggleFilter(desserts, d);
    if (desserts.contains(Dessert.none)) note.clear();
  }
}

const _limits = <double?>[null, 0.5, 15, 20, 28, 35, 40];

class AfterDinnerSection extends StatelessWidget {
  final AfterDinnerDraft draft;
  final VoidCallback onChanged;
  final bool locating;
  final VoidCallback onGps;
  final VoidCallback onOpenShelf;

  /// Occasione "Fine Pasto": solo i filtri, senza interruttore né piatto
  /// (che si scrive nel campo in cima alla Home).
  final bool standalone;

  /// Zone del pasto, se quel filtro è attivo.
  final List<String> mealZones;
  final String defaultZone;

  const AfterDinnerSection({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.locating,
    required this.onGps,
    required this.onOpenShelf,
    this.mealZones = const [],
    this.defaultZone = '',
    this.standalone = false,
  });

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  Widget _label(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 14),
    child: Text(
      context.tr(t),
      style: sans(
        size: 13,
        weight: FontWeight.w700,
        color: context.colors.textSecondary,
      ),
    ),
  );

  /// Gruppo multi-selezione con "Libero" attivo quando non c'è nulla.
  Widget _options<T extends FilterOption>(
    BuildContext context,
    List<T> values,
    Set<T> selected,
    ValueChanged<Set<T>> apply,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoicePill(
        label: context.tr('Libero'),
        selected: selected.isEmpty,
        onTap: () => _set(() => apply(<T>{})),
      ),
      for (final v in values)
        ToggleFilterChip(
          label: context.tr(v.label),
          selected: selected.contains(v),
          onChanged: (_) => _set(() => apply(toggleFilter(selected, v))),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final d = draft;
    final shelf = ShelfCard(
      title: 'Scegli tra queste per il Fine Pasto (Carta / Scaffale)',
      subtitle:
          'Fotografa 1–3 pagine della carta dolci, amari o champagne '
          '(o scrivi la lista): per il fine pasto scelgo solo tra quelle',
      activeNote: 'Per il Fine Pasto scelgo solo tra queste.',
      draft: d.shelf,
      onOpen: onOpenShelf,
      onClear: () => _set(d.shelf.clear),
    );
    final territory = TerritorySection(
      title: 'Filtra territorio fine pasto',
      offText: 'Nessun limite geografico',
      enabled: d.filterTerritory,
      locating: locating,
      zones: d.zones,
      onToggle: (on) => _set(() {
        d.filterTerritory = on;
        if (on && d.zones.isEmpty && defaultZone.isNotEmpty) {
          d.zones = [defaultZone];
        }
      }),
      onChanged: (z) => _set(() => d.zones = z),
      onGps: onGps,
      onUseMealZones: mealZones.isEmpty
          ? null
          : () => _set(() => d.zones = List.of(mealZones)),
    );
    if (standalone) {
      return Column(
        children: [
          _filters(context),
          const SizedBox(height: 10),
          territory,
          const SizedBox(height: 10),
          shelf,
        ],
      );
    }
    return Column(
      children: [
        Material(
          color: context.colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: d.enabled ? context.colors.wine : context.colors.border,
            ),
          ),
          child: SwitchListTile(
            key: const ValueKey('after-dinner'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            value: d.enabled,
            onChanged: (v) => _set(() => d.enabled = v),
            title: Text(
              context.tr('🍸 Includi Fine Pasto (opzionale)'),
              style: sans(size: 14, weight: FontWeight.w700),
            ),
            subtitle: Text(
              context.tr(
                  'Amari, distillati, cocktail: con il pasto o anche da solo'),
              style: sans(size: 12, color: context.colors.textSecondary),
            ),
          ),
        ),
        if (d.enabled) ...[
          const SizedBox(height: 10),
          shelf,
          const SizedBox(height: 10),
          _filters(context),
          const SizedBox(height: 10),
          territory,
        ],
      ],
    );
  }

  List<Widget> _dish(BuildContext context) {
    final d = draft;
    return [
      _label(context, 'Cosa mangi a fine pasto (opzionale)'),
      TextField(
        onTapOutside: dismissOnTapOutside,
        controller: d.note,
        focusNode: d.noteFocus,
        minLines: 1,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => _set(d.dropNoneIfTyped),
        decoration: InputDecoration(
          isDense: true,
          hintText: context.tr('es. tiramisù, torta di mele'),
        ),
      ),
      KeyboardDoneButton(focusNode: d.noteFocus),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in Dessert.values)
            ToggleFilterChip(
              label: context.tr(v.label),
              selected: d.desserts.contains(v),
              onChanged: (_) => _set(() => d.toggleDessert(v)),
            ),
        ],
      ),
    ];
  }

  /// Sotto-filtri in un blocco a sé, sotto tutti i chip della tipologia.
  Widget _bubbles(BuildContext context) {
    final d = draft;
    return Container(
      key: const ValueKey('bubbles-panel'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: context.colors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(context, 'Colore bollicine'),
          _options(
            context,
            BubbleColor.values,
            d.bubbleColors,
            (v) => d.bubbleColors = v,
          ),
          _label(context, 'Dosaggio / Stile bollicine'),
          _options(
            context,
            BubbleStyle.values,
            d.bubbleStyles,
            (v) => d.bubbleStyles = v,
          ),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final d = draft;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!standalone) ..._dish(context),
          _label(context, 'Tipologia Fine Pasto'),
          _options(context, AfterDinnerType.values, d.types, (v) => d.types = v),
          if (d.types.contains(AfterDinnerType.bubbles)) _bubbles(context),
          _label(context, 'Carattere / Stile'),
          _options(context, AfterDinnerStyle.values, d.styles, (v) => d.styles = v),
          _label(context, 'Gradazione massima Fine Pasto'),
          SingleChildScrollView(
            key: const ValueKey('after-abv'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final v in _limits) ...[
                  ChoicePill(
                    label: v == null
                        ? context.tr('Libera')
                        : v <= 0.5
                        ? context.tr('Analcolico (≤0,5°)')
                        : 'Max ${abvNumber(v)}°',
                    selected: d.maxAbv == v,
                    onTap: () => _set(() => d.maxAbv = v),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          _label(context, 'Prezzo massimo Fine Pasto (€, opzionale)'),
          BudgetPicker(
            key: const ValueKey('after-budget'),
            value: d.maxPriceEur,
            onChanged: (v) => _set(() => d.maxPriceEur = v),
          ),
        ],
      ),
    );
  }
}
