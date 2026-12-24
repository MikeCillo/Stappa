import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/cellar_query.dart';
import '../widgets/bottle_actions.dart';
import '../widgets/bottle_form.dart';
import '../widgets/bottle_sheet.dart';
import '../widgets/category_style.dart';
import '../widgets/filter_chips.dart';
import '../widgets/keyboard.dart';

class CellarScreen extends StatefulWidget {
  const CellarScreen({super.key});

  @override
  State<CellarScreen> createState() => _CellarScreenState();
}

class _CellarScreenState extends State<CellarScreen> {
  BottleCategory? _category; // null = tutte
  String? _subtype; // null = tutti
  CellarSort _sort = CellarSort.recent;
  bool _ascending = CellarSort.recent.ascendingByDefault;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _chipRow(Key key, List<Widget> chips) => SizedBox(
    height: 48,
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      key: key,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final (i, c) in chips.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            c,
          ],
        ],
      ),
    ),
  );

  Widget _sortBar(int total) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // La freccia può andare a capo con testo ingrandito.
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(context.tr('Ordina per:'),
                      style: sans(size: 12.5, color: context.colors.textSecondary)),
                  const SizedBox(width: 6),
                  DropdownButton<CellarSort>(
                    key: const ValueKey('cellar-sort'),
                    value: _sort,
                    underline: const SizedBox.shrink(),
                    borderRadius: BorderRadius.circular(12),
                    style: sans(
                        size: 13,
                        weight: FontWeight.w700,
                        color: context.colors.text),
                    items: [
                      for (final s in CellarSort.values)
                        DropdownMenuItem(value: s, child: Text(context.tr(s.label))),
                    ],
                    onChanged: (s) => setState(() {
                      _sort = s ?? _sort;
                      _ascending = _sort.ascendingByDefault;
                    }),
                  ),
                  IconButton(
                    tooltip:
                        context.tr(
                        _ascending ? 'Ordine crescente' : 'Ordine decrescente'),
                    onPressed: () => setState(() => _ascending = !_ascending),
                    icon: Icon(
                        _ascending ? Icons.arrow_upward : Icons.arrow_downward,
                        size: 20,
                        color: context.colors.wine),
                  ),
                ]),
                Text(context.tr('{n} bottiglie', {'n': total}),
                    style: sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: context.colors.textSecondary)),
              ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final query = _search.text;
    final inCategory = searchCellar(
      state.cellar,
      query: query,
      category: _category,
    );
    final subtypes = subtypesOf(inCategory);
    // Il sottotipo scelto vale solo finché è ancora presente.
    final subtype = subtypes
        .where((s) => s.toLowerCase() == _subtype?.toLowerCase())
        .firstOrNull;
    final list = sortCellar(
      inCategory
          .where(
            (b) =>
                subtype == null ||
                b.subtype?.toLowerCase() == subtype.toLowerCase(),
          )
          .toList(),
      _sort,
      _ascending,
    );
    final found = searchCellar(state.cellar, query: query);
    int count(BottleCategory? c) => found
        .where((b) => c == null || b.category == c)
        .fold(0, (sum, b) => sum + b.quantity);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: TextField(
            onTapOutside: dismissOnTapOutside,
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: context.tr('Cerca nome, zona, colore, uve'),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: context.tr('Cancella ricerca'),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        _chipRow(const ValueKey('cellar-categories'), [
          ChoicePill(
            label: context.tr('Tutte'),
            count: count(null),
            selected: _category == null,
            onTap: () => setState(() => _category = null),
          ),
          for (final c in BottleCategory.values)
            ChoicePill(
              label: context.tr(c.label),
              count: count(c),
              selected: _category == c,
              color: categoryColor(context, c),
              onTap: () => setState(() => _category = c),
            ),
        ]),
        if (subtypes.isNotEmpty)
          _chipRow(const ValueKey('cellar-subtypes'), [
            ChoicePill(
              label: context.tr('Tutti'),
              selected: subtype == null,
              onTap: () => setState(() => _subtype = null),
            ),
            for (final s in subtypes)
              ChoicePill(
                label: context.tr(s),
                selected: subtype == s,
                onTap: () => setState(() => _subtype = s),
              ),
          ]),
        _sortBar(state.cellarCount),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddBottleSheet(context),
        icon: const Icon(Icons.add),
        label: Text(
          context.tr('Aggiungi'),
          style: sans(weight: FontWeight.w700, color: context.colors.onWine),
        ),
      ),
      // I filtri scorrono con la lista: resta spazio anche sugli schermi piccoli.
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: header),
          if (list.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  context.tr(state.cellar.isEmpty
                      ? 'La dispensa è vuota.\nAggiungi le bottiglie che hai in casa e Stappa! le userà per consigliarti.'
                      : 'Nessuna bottiglia corrisponde ai filtri.'),
                  textAlign: TextAlign.center,
                  style: sans(color: context.colors.textSecondary, height: 1.5),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final bottle = list[i];
                  void delete() => deleteBottleWithUndo(
                    ScaffoldMessenger.of(this.context),
                    state,
                    bottle,
                  );
                  return Dismissible(
                    key: ValueKey(bottle.id),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => delete(),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      decoration: BoxDecoration(
                        color: context.colors.wine.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: context.colors.wine,
                      ),
                    ),
                    child: _BottleCard(
                      bottle: bottle,
                      onMinus: () =>
                          state.setQuantity(bottle, bottle.quantity - 1),
                      onPlus: () =>
                          state.setQuantity(bottle, bottle.quantity + 1),
                      onUncork: () => uncorkBottle(this.context, state, bottle),
                      onDelete: delete,
                      onOpen: () => showBottleSheet(this.context, bottle.id),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _BottleCard extends StatelessWidget {
  final Bottle bottle;
  final VoidCallback onMinus, onPlus, onUncork, onDelete, onOpen;
  const _BottleCard(
      {required this.bottle,
      required this.onMinus,
      required this.onPlus,
      required this.onUncork,
      required this.onDelete,
      required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final b = bottle;
    final color = categoryColor(context, b.category);
    final sub = [b.denomination, b.region, b.vintage].where((e) => e.isNotEmpty).join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(b.name, style: serif(size: 18, weight: FontWeight.w700))),
              const SizedBox(width: 8),
              TypeBadge(label: context.tr(b.category.shortLabel), color: color),
              const SizedBox(width: 8),
              Text('x${b.quantity}', style: sans(size: 15, weight: FontWeight.w800, color: color)),
            ]),
            if (sub.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(sub, style: sans(size: 13, color: context.colors.textSecondary)),
            ],
            if (b.abv != null || b.subtype != null) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (b.subtype != null)
                  TypeBadge(label: context.tr(b.subtype!), color: color),
                if (b.abv != null) AbvBadge(formatAbv(b.abv)),
              ]),
            ],
            if (b.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(b.notes, style: sans(size: 12.5, color: context.colors.textSecondary)),
            ],
            const SizedBox(height: 10),
            // Va su due righe sugli schermi stretti o con testo ingrandito.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton.outlined(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.tr('Meno'),
                          onPressed: b.quantity > 1 ? onMinus : null,
                          icon: const Icon(Icons.remove, size: 18)),
                      const SizedBox(width: 6),
                      IconButton.outlined(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.tr('Più'),
                          onPressed: onPlus,
                          icon: const Icon(Icons.add, size: 18)),
                    ]),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: context.tr('Elimina'),
                          onPressed: onDelete,
                          icon: Icon(Icons.delete_outline,
                              size: 20, color: context.colors.textSecondary)),
                      TextButton.icon(
                        onPressed: onUncork,
                        icon: const Icon(Icons.celebration_outlined, size: 18),
                        label: Text(context.tr('Stappata!'),
                            style: sans(weight: FontWeight.w700)),
                        style: TextButton.styleFrom(
                            foregroundColor: context.colors.green),
                      ),
                    ]),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}
