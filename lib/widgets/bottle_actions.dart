import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../models/bottle.dart';

/// Elimina subito, con possibilità di annullare.
void deleteBottleWithUndo(
    ScaffoldMessengerState messenger, AppState state, Bottle b) {
  final index = state.cellar.indexWhere((e) => e.id == b.id);
  if (index == -1) return;
  final removed = state.cellar[index];
  state.removeBottle(b.id);
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      persist: false,
      content: Text(AppStrings.of(messenger.context)(
          '“{name}” eliminata', {'name': removed.name})),
      action: SnackBarAction(
          label: AppStrings.of(messenger.context)('Annulla'),
          onPressed: () => state.restoreBottle(removed, index)),
    ));
}

/// "Stappata!": -1, chiedendo conferma prima di togliere l'ultima.
Future<void> uncorkBottle(
    BuildContext context, AppState state, Bottle b) async {
  if (b.quantity > 1) {
    await state.setQuantity(b, b.quantity - 1);
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(context.tr('Ultima bottiglia')),
      content: Text(context.tr(
          'Stappando “{name}” finisce la scorta. Rimuoverla dalla dispensa?',
          {'name': b.name})),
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
  if (ok == true) await state.removeBottle(b.id);
}
