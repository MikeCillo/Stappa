import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/narration.dart';
import '../core/theme.dart';
import '../models/favorite_bottle.dart';
import '../services/ai_provider.dart';
import '../services/tts_service.dart';
import 'add_to_cellar_sheet.dart';
import 'app_sheet.dart';
import 'category_style.dart';
import 'favorite_button.dart';
import 'filter_chips.dart';
import 'listen_button.dart';
import 'sommelier_card.dart';
import 'keyboard.dart';

/// Scheda completa, disponibile offline.
Future<void> showFavoriteSheet(BuildContext context, String id) {
  final messenger = ScaffoldMessenger.of(context);
  return showAppSheet(
    context,
    title: 'Preferito',
    builder: (_) => _FavoriteSheet(id: id, messenger: messenger),
  );
}

class _FavoriteSheet extends StatefulWidget {
  final String id;
  final ScaffoldMessengerState messenger;
  const _FavoriteSheet({required this.id, required this.messenger});

  @override
  State<_FavoriteSheet> createState() => _FavoriteSheetState();
}

class _FavoriteSheetState extends State<_FavoriteSheet> {
  TextEditingController? _note;
  TtsService? _tts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    _tts = state.tts;
    _note ??= TextEditingController(
      text:
          state.favorites
              .where((f) => f.id == widget.id)
              .firstOrNull
              ?.personalNote ??
          '',
    );
  }

  @override
  void dispose() {
    _tts?.stop();
    _note?.dispose();
    super.dispose();
  }

  Widget _title(String title) => Text(
    title,
    style: sans(
      size: 12,
      weight: FontWeight.w800,
      color: context.colors.textSecondary,
    ).copyWith(letterSpacing: 0.6),
  );

  Widget _section(String title, String body) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(title),
        const SizedBox(height: 4),
        Text(body, style: sans(size: 14, height: 1.5)),
      ],
    ),
  );

  /// Aggiunge un piatto, oppure modifica quello in posizione [index].
  Future<void> _editDish(AppState state, {int? index}) async {
    final current = state.favorites.where((f) => f.id == widget.id).firstOrNull;
    if (current == null) return;
    final text = await showDialog<String>(
      context: context,
      builder: (_) =>
          _DishDialog(initial: index == null ? '' : current.savedDishes[index]),
    );
    if (text == null || text.trim().isEmpty) return;
    final dishes = [...current.savedDishes];
    index == null ? dishes.add(text.trim()) : dishes[index] = text.trim();
    await state.setFavoriteDishes(widget.id, dishes);
  }

  Widget _paired(AppState state, FavoriteBottle f) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.colors.background,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr('Abbinato a'), style: serif(size: 15)),
        if (f.pairedCourse != null) ...[
          const SizedBox(height: 8),
          Text(context.tr(f.pairedCourse!), style: sans(size: 14, weight: FontWeight.w700)),
        ],
        if (f.pairedMenu != null && f.pairedMenu != f.pairedCourse) ...[
          const SizedBox(height: 4),
          Text(f.pairedMenu!, style: sans(size: 13.5, height: 1.5)),
        ],
        if (f.pairingReason != null) ...[
          const SizedBox(height: 6),
          Text(
            f.pairingReason!,
            style: sans(size: 13, color: context.colors.textSecondary, height: 1.5),
          ),
        ],
        const SizedBox(height: 8),
        for (final (i, dish) in f.savedDishes.indexed)
          Row(
            children: [
              Expanded(child: Text('•  $dish', style: sans(size: 14))),
              IconButton(
                tooltip: context.tr('Modifica piatto'),
                onPressed: () => _editDish(state, index: i),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: context.tr('Togli piatto'),
                onPressed: () => state.setFavoriteDishes(
                  f.id,
                  [...f.savedDishes]..removeAt(i),
                ),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        TextButton.icon(
          onPressed: () => _editDish(state),
          icon: const Icon(Icons.add, size: 18),
          label: Text(context.tr('Aggiungi piatto / menù')),
        ),
      ],
    ),
  );

  /// Menù già noti: due scelte rapide, o direttamente i nuovi piatti.
  Future<void> _repropose(AppState state, FavoriteBottle f) async {
    final menus = <String>{
      ?f.pairedMenu,
      ?f.pairedCourse,
      ...f.savedDishes,
    }.where((m) => m != 'Fine Pasto').toList();
    if (menus.isEmpty) return _findDishes(f);
    // '' = cerca nuovi piatti.
    final choice = await showAppSheet<String>(
      context,
      title: 'Riproponi abbinamento',
      builder: (ctx) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in menus)
              ListTile(
                leading: Icon(
                  Icons.restaurant_menu,
                  color: context.colors.wine,
                ),
                title: Text(
                  context.tr('Riproponi questo menù/piatto'),
                  style: sans(weight: FontWeight.w700),
                ),
                subtitle: Text(m, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(ctx, m),
              ),
            ListTile(
              leading: Icon(Icons.auto_awesome, color: context.colors.beer),
              title: Text(
                context.tr('Trova nuovi piatti per questa bottiglia'),
                style: sans(weight: FontWeight.w700),
              ),
              onTap: () => Navigator.pop(ctx, ''),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice.isEmpty) return _findDishes(f);
    Navigator.of(context).pop();
    state.menuRequest.value = MenuRequest(choice);
  }

  Future<void> _findDishes(FavoriteBottle f) => showAppSheet(
    context,
    title: 'Nuovi piatti',
    builder: (_) => _NewDishes(id: f.id),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final index = state.favorites.indexWhere((f) => f.id == widget.id);
    if (index == -1) return const SizedBox.shrink();
    final f = state.favorites[index];
    final cocktailWithoutBase =
        f.recipe != null && f.recipe!.baseSpirit.isEmpty;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              TypeBadge(
                label: context.tr(f.beverageType.shortLabel),
                color: categoryColor(context, f.beverageType),
              ),
              if (f.subtype != null)
                TypeBadge(
                  label: context.tr(f.subtype!),
                  color: categoryColor(context, f.beverageType),
                ),
              if (f.abv.isNotEmpty) AbvBadge(f.abv),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            f.name,
            style: serif(size: 24, weight: FontWeight.w700, height: 1.2),
          ),
          if (f.originOrStyle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              context.tr(f.originOrStyle),
              style: sans(size: 13.5, color: context.colors.textSecondary),
            ),
          ],
          _paired(state, f),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _repropose(state, f),
            child: Text(context.tr('🔄 Riproponi abbinamento')),
          ),
          if (f.recipe != null) ...[
            const SizedBox(height: 16),
            RecipeBox(f.recipe!),
          ],
          if (f.identikit.isNotEmpty) _section(context.tr('Identikit'), f.identikit),
          if (f.glassType.isNotEmpty || f.servingTemp.isNotEmpty) ...[
            const SizedBox(height: 16),
            ServiceBox(
              glassType: f.glassType,
              glassReason: f.glassReason,
              servingTemp: f.servingTemp,
            ),
          ],
          if (f.suggestedPairings.isNotEmpty)
            _section(
              context.tr('Abbinamenti suggeriti'),
              f.suggestedPairings.map((p) => '•  $p').join('\n'),
            ),
          const SizedBox(height: 16),
          TextField(
            onTapOutside: dismissOnTapOutside,
            controller: _note,
            onChanged: (v) => state.setFavoriteNote(f.id, v),
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: context.tr('Nota personale')),
          ),
          const SizedBox(height: 16),
          ListenButton(
            id: 'favorite:${f.id}',
            style: ListenStyle.outlined,
            text: () => speechForFavorite(f,
                language: AppStrings.of(context).language),
          ),
          if (!cocktailWithoutBase) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () =>
                  showAddToCellarSheet(context, bottleFromFavorite(f)),
              icon: const Icon(Icons.add, size: 20),
              label: Text(
                f.recipe != null ? context.tr('Base in Dispensa') : context.tr('In Dispensa'),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Center(
            child: TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                state.removeFavorite(f.id);
                showFavoriteRemoved(widget.messenger, state, f, index);
              },
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(context.tr('Rimuovi dai preferiti')),
            ),
          ),
        ],
      ),
    );
  }
}

class _DishDialog extends StatefulWidget {
  final String initial;
  const _DishDialog({required this.initial});

  @override
  State<_DishDialog> createState() => _DishDialogState();
}

class _DishDialogState extends State<_DishDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Piatto / menù')),
    content: TextField(
      onTapOutside: dismissOnTapOutside,
      controller: _text,
      autofocus: true,
      minLines: 1,
      maxLines: 3,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: context.tr('es. Pizzelle fritte')),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Annulla')),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _text.text),
        child: Text(context.tr('Salva')),
      ),
    ],
  );
}

/// Chiede al sommelier altri abbinamenti per un preferito.
class _NewDishes extends StatefulWidget {
  final String id;
  const _NewDishes({required this.id});

  @override
  State<_NewDishes> createState() => _NewDishesState();
}

class _NewDishesState extends State<_NewDishes> {
  List<String>? _dishes;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    final f = state.favorites.where((f) => f.id == widget.id).firstOrNull;
    if (f == null) return;
    setState(() => _error = null);
    final known = {...f.suggestedPairings, ...f.savedDishes};
    try {
      final details = await state.ai.describeBottle(
        f.toBottle(f.id),
        avoid: known.toList(),
      );
      final lower = known.map((e) => e.toLowerCase()).toSet();
      final fresh = details.pairings
          .where((p) => !lower.contains(p.toLowerCase()))
          .toList();
      if (mounted) setState(() => _dishes = fresh);
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Qualcosa è andato storto. Riprova.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final f = state.favorites.where((f) => f.id == widget.id).firstOrNull;
    if (f == null) return const SizedBox.shrink();
    final dishes = _dishes;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            Text(context.tr(_error!), textAlign: TextAlign.center, style: sans()),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: Text(context.tr('Riprova'))),
          ] else if (dishes == null)
            Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: context.colors.wine),
            )
          else if (dishes.isEmpty)
            Text(context.tr('Nessun piatto nuovo da proporre.'), style: sans())
          else
            for (final dish in dishes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(dish, style: sans(size: 14)),
                trailing: f.savedDishes.contains(dish)
                    ? Icon(Icons.check, color: context.colors.green)
                    : TextButton(
                        onPressed: () => state.setFavoriteDishes(f.id, [
                          ...f.savedDishes,
                          dish,
                        ]),
                        child: Text(context.tr('Ricorda')),
                      ),
              ),
        ],
      ),
    );
  }
}
