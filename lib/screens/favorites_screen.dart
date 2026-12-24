import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../widgets/category_style.dart';
import '../widgets/favorite_button.dart';
import '../widgets/favorite_sheet.dart';
import '../widgets/filter_chips.dart';
import '../widgets/keyboard.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  BottleCategory? _filter; // null = tutti
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _empty(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text,
              textAlign: TextAlign.center,
              style: sans(color: context.colors.textSecondary, height: 1.5)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.favorites.isEmpty) {
      return _empty(
          context.tr('Nessun preferito.\nTocca ♡ su una proposta o su una bottiglia in dispensa.'));
    }
    final query = _search.text.trim().toLowerCase();
    final list = state.favorites
        .where((f) => _filter == null || f.beverageType == _filter)
        .where((f) => [
              f.name,
              f.originOrStyle,
              f.subtype ?? '',
              f.pairedMenu ?? '',
              ...f.savedDishes,
            ].join(' ').toLowerCase().contains(query))
        .toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: TextField(
          onTapOutside: dismissOnTapOutside,
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search, size: 20),
            hintText: context.tr('Cerca per nome o zona'),
          ),
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            ChoicePill(
                label: context.tr('Tutti'),
                selected: _filter == null,
                onTap: () => setState(() => _filter = null)),
            for (final c in BottleCategory.values) ...[
              const SizedBox(width: 8),
              ChoicePill(
                  label: context.tr(c.filterLabel),
                  selected: _filter == c,
                  color: categoryColor(context, c),
                  onTap: () => setState(() => _filter = c)),
            ],
          ],
        ),
      ),
      Expanded(
        child: list.isEmpty
            ? _empty(context.tr('Nessun preferito corrisponde alla ricerca.'))
            : ListView.separated(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _FavoriteCard(list[i]),
              ),
      ),
    ]);
  }
}

class _FavoriteCard extends StatelessWidget {
  final FavoriteBottle favorite;
  const _FavoriteCard(this.favorite);

  @override
  Widget build(BuildContext context) {
    final f = favorite;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showFavoriteSheet(context, f.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(f.name,
                      style: serif(size: 18, weight: FontWeight.w700))),
              FavoriteButton(
                  name: f.name, type: f.beverageType, create: () => f),
            ]),
            if (f.originOrStyle.isNotEmpty) ...[
              Text(context.tr(f.originOrStyle),
                  style: sans(size: 13, color: context.colors.textSecondary)),
              const SizedBox(height: 8),
            ],
            Wrap(spacing: 8, runSpacing: 6, children: [
              TypeBadge(
                  label: context.tr(f.beverageType.shortLabel),
                  color: categoryColor(context, f.beverageType)),
              if (f.abv.isNotEmpty) AbvBadge(f.abv),
            ]),
            if (f.pairedCourse != null || f.pairedMenu != null) ...[
              const SizedBox(height: 8),
              Text('${context.tr('Abbinato a')}: ${context.tr(f.pairedCourse ?? f.pairedMenu!)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sans(size: 12.5, color: context.colors.textSecondary)),
            ],
          ]),
        ),
      ),
    );
  }
}
