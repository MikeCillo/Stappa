import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/pairing_result.dart';
import '../widgets/category_style.dart';
import '../widgets/filter_chips.dart';
import 'result_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  void _delete(BuildContext context, AppState state, SavedPairing item) {
    final previous = state.history;
    state.removeFromHistory(item.id);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(context.tr('Abbinamento eliminato')),
        action: SnackBarAction(label: context.tr('Annulla'), onPressed: () => state.restoreHistory(previous)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.history;
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(context.tr('Nessun abbinamento salvato.\nSalva un consiglio dalla schermata risultato.'),
              textAlign: TextAlign.center,
              style: sans(color: context.colors.textSecondary, height: 1.5)),
        ),
      );
    }
    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final it = items[i];
        return Dismissible(
          key: ValueKey(it.id),
          direction: DismissDirection.endToStart,
          onDismissed: (_) => _delete(context, state, it),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
                color: context.colors.wine.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18)),
            child: Icon(Icons.delete_outline, color: context.colors.wine),
          ),
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ResultScreen(
                          request: it.request,
                          initialResult: it.result,
                          alreadySaved: true))),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text('${context.tr(it.request.occasion)} · ${_date(it.date)}',
                            style: sans(size: 12.5, weight: FontWeight.w700, color: context.colors.textSecondary))),
                    IconButton(
                      tooltip: context.tr('Elimina'),
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.delete_outline, size: 20, color: context.colors.textSecondary),
                      onPressed: () => _delete(context, state, it),
                    ),
                  ]),
                  Text(
                      it.request.menu.isNotEmpty
                          ? it.request.menu
                          : it.request.tags.isNotEmpty
                              ? it.request.tags.map(context.tr).join(' · ')
                              : it.request.directAfterDinner &&
                                      it.request.dessertText.isNotEmpty
                                  ? '🍸 ${dessertLabel(it.request, AppStrings.of(context))}'
                                  : it.request.afterDinnerOnly
                                  ? '🍸 ${context.tr('Solo Fine Pasto')}'
                                  : context.tr('Scelta da scaffale / carta'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: serif(size: 16)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    // La prima scelta di ogni portata.
                    for (final c in it.result.courses)
                      TypeBadge(
                          label: c.options.first.name,
                          color: categoryColor(context, c.options.first.beverageType)),
                  ]),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
