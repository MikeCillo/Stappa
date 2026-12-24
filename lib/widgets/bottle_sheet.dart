import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/narration.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../services/tts_service.dart';
import 'app_sheet.dart';
import 'bottle_actions.dart';
import 'bottle_form.dart';
import 'category_style.dart';
import 'favorite_button.dart';
import 'filter_chips.dart';
import 'listen_button.dart';

/// Scheda rapida sommelier di una bottiglia in dispensa.
Future<void> showBottleSheet(BuildContext context, String bottleId) {
  // Il messenger della dispensa resta valido dopo la chiusura della scheda.
  final messenger = ScaffoldMessenger.of(context);
  return showAppSheet(
    context,
    title: 'Scheda bottiglia',
    builder: (_) => _BottleSheet(bottleId: bottleId, messenger: messenger),
  );
}

class _BottleSheet extends StatefulWidget {
  final String bottleId;
  final ScaffoldMessengerState messenger;
  const _BottleSheet({required this.bottleId, required this.messenger});

  @override
  State<_BottleSheet> createState() => _BottleSheetState();
}

class _BottleSheetState extends State<_BottleSheet> {
  TtsService? _tts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tts = AppScope.of(context).tts;
  }

  @override
  void dispose() {
    _tts?.stop();
    super.dispose();
  }

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: sans(
                      size: 12,
                      weight: FontWeight.w800,
                      color: context.colors.textSecondary)
                  .copyWith(letterSpacing: 0.6)),
          const SizedBox(height: 4),
          child,
        ]),
      );

  Widget _body(String text) => Text(text, style: sans(size: 14, height: 1.5));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final b = state.bottleById(widget.bottleId);
    if (b == null) return const SizedBox.shrink();
    final color = categoryColor(context, b.category);
    final d = b.details;
    final error = state.describeError(b);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Wrap(spacing: 8, runSpacing: 6, children: [
              TypeBadge(label: context.tr(b.category.label), color: color),
              if (b.subtype != null)
                TypeBadge(label: context.tr(b.subtype!), color: color),
              if (b.abv != null) AbvBadge(formatAbv(b.abv)),
              TypeBadge(
                  label: 'x${b.quantity}', color: context.colors.textSecondary),
              if (b.vintage.isNotEmpty)
                TypeBadge(
                    label: '${context.tr('Annata')} ${b.vintage}',
                    color: context.colors.textSecondary),
              ])),
              FavoriteButton(
                  name: b.name,
                  type: b.category,
                  create: () => FavoriteBottle.fromBottle(b)),
            ]),
            const SizedBox(height: 12),
            Text(b.name,
                style: serif(size: 24, weight: FontWeight.w700, height: 1.2)),
            for (final line in [b.denomination, b.region])
              if (line.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(line,
                      style:
                          sans(size: 13.5, color: context.colors.textSecondary)),
                ),
            if (b.notes.isNotEmpty) _section(context.tr('Note'), _body(b.notes)),
            if (d != null) ...[
              if (d.description.isNotEmpty)
                _section(context.tr('Identikit'), _body(d.description)),
              if (d.grapesOrIngredients.isNotEmpty)
                _section(context.tr(grapesLabel(b)), _body(d.grapesOrIngredients)),
              if (d.servingTemp.isNotEmpty || d.glassType.isNotEmpty)
                _section(
                  context.tr('Servizio perfetto'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: context.colors.background,
                        borderRadius: BorderRadius.circular(14)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (d.servingTemp.isNotEmpty)
                            _body('🌡️ ${d.servingTemp}'),
                          if (d.glassType.isNotEmpty)
                            _body('🥂 ${d.glassType}'),
                          if (d.glassReason.isNotEmpty)
                            Text(d.glassReason,
                                style: sans(
                                    size: 12.5,
                                    color: context.colors.textSecondary,
                                    height: 1.4)),
                        ]),
                  ),
                ),
              if (d.pairings.isNotEmpty)
                _section(
                  context.tr('Abbinamenti suggeriti'),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final p in d.pairings) _body('•  $p'),
                      ]),
                ),
            ] else ...[
              const SizedBox(height: 18),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(context.tr(error), style: sans(size: 13, color: color)),
                ),
              FilledButton(
                onPressed: state.isDescribing(b)
                    ? null
                    : () => state.generateDetails(b.id),
                child: state.isDescribing(b)
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: context.colors.wine))
                    : Text(context.tr('✨ Genera scheda sommelier')),
              ),
            ],
            const SizedBox(height: 22),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 4, children: [
              ListenButton(
                  id: 'bottle:${b.id}',
                  label: 'Ascolta scheda',
                  style: ListenStyle.text,
                  text: () => speechForBottle(b,
                      language: AppStrings.of(context).language)),
              TextButton.icon(
                onPressed: () {
                  state.tts.stop();
                  showBottleFormSheet(context, existing: b);
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(context.tr('Modifica')),
              ),
              TextButton.icon(
                onPressed: () async {
                  await uncorkBottle(context, state, b);
                  if (context.mounted && state.bottleById(b.id) == null) {
                    Navigator.pop(context);
                  }
                },
                icon: const Icon(Icons.celebration_outlined, size: 18),
                label: Text(context.tr('Stappata (-1)')),
                style: TextButton.styleFrom(foregroundColor: context.colors.green),
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  deleteBottleWithUndo(widget.messenger, state, b);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(context.tr('Elimina')),
              ),
            ]),
          ]),
    );
  }
}
