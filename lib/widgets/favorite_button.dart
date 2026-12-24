import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';

/// ♥ / ♡: aggiunge o toglie la bottiglia dai preferiti.
class FavoriteButton extends StatelessWidget {
  final String name;
  final BottleCategory type;

  /// Costruisce il preferito da salvare al primo tocco.
  final FavoriteBottle Function() create;

  const FavoriteButton(
      {super.key, required this.name, required this.type, required this.create});

  Future<void> _toggle(BuildContext context) async {
    final state = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = state.favoriteFor(name, type);
    if (saved == null) {
      await state.addFavorite(create());
      return;
    }
    // Note e piatti scritti a mano non si perdono con un tocco distratto.
    if (saved.personalNote.trim().isNotEmpty || saved.savedDishes.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.tr('Rimuovere dai preferiti?')),
          content: Text(
              context.tr('Perderai anche la tua nota e i piatti che hai salvato.')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(context.tr('Annulla'))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(context.tr('Rimuovi'))),
          ],
        ),
      );
      if (ok != true) return;
    }
    final index = state.favorites.indexWhere((f) => f.id == saved.id);
    await state.removeFavorite(saved.id);
    showFavoriteRemoved(messenger, state, saved, index);
  }

  @override
  Widget build(BuildContext context) {
    final on = AppScope.of(context).favoriteFor(name, type) != null;
    return IconButton(
      tooltip: context.tr(on ? 'Togli dai preferiti' : 'Preferito'),
      visualDensity: VisualDensity.compact,
      color: context.colors.wine,
      onPressed: () => _toggle(context),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: Icon(on ? Icons.favorite : Icons.favorite_border,
            key: ValueKey(on), size: 22),
      ),
    );
  }
}

void showFavoriteRemoved(ScaffoldMessengerState messenger, AppState state,
    FavoriteBottle removed, int index) {
  if (!messenger.mounted) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      persist: false,
      content: Text(AppStrings.of(messenger.context)(
          '“{name}” rimossa dai preferiti', {'name': removed.name})),
      action: SnackBarAction(
          label: AppStrings.of(messenger.context)('Annulla'),
          onPressed: () => state.addFavorite(removed, index: index)),
    ));
}
