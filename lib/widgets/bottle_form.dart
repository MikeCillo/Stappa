import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/bottle.dart';
import '../services/ai_provider.dart';
import '../services/image_service.dart';
import 'app_sheet.dart';
import 'category_style.dart';
import 'filter_chips.dart';
import 'photo_source_sheet.dart';
import 'keyboard.dart';

/// Bottom sheet a doppia scelta: inserimento manuale o scansione etichetta.
Future<void> showAddBottleSheet(BuildContext context) async {
  final choice = await showAppSheet<String>(
    context,
    title: 'Aggiungi una bottiglia',
    builder: (ctx) => SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: Icon(Icons.edit_outlined, color: context.colors.wine),
          title: Text(context.tr('Inserimento manuale veloce'), style: sans(weight: FontWeight.w600)),
          onTap: () => Navigator.pop(ctx, 'manual'),
        ),
        ListTile(
          leading: Icon(Icons.photo_camera_outlined, color: context.colors.wine),
          title: Text(context.tr('Scansiona etichetta'), style: sans(weight: FontWeight.w600)),
          subtitle: Text(context.tr('Scatta o scegli una foto, compilo io i campi'),
              style: sans(size: 12.5, color: context.colors.textSecondary)),
          onTap: () => Navigator.pop(ctx, 'scan'),
        ),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;

  BottleDraft? draft;
  if (choice == 'scan') {
    draft = await _scanFlow(context);
    if (draft == null || !context.mounted) return;
  }
  await showBottleFormSheet(context, draft: draft);
}

Future<BottleDraft?> _scanFlow(BuildContext context) async {
  final source = await pickPhotoSource(context);
  if (source == null || !context.mounted) return null;
  final state = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context, rootNavigator: true);
  final imageError = context.tr('Impossibile acquisire l\'immagine.');
  try {
    final img = await ImageService.pick(source);
    if (img == null) return null;
    if (!context.mounted) return null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator(color: context.colors.wine))),
    );
    try {
      return await state.ai.scanBottleLabel(img.bytes, img.mime);
    } finally {
      nav.pop();
    }
  } on AiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(
        SnackBar(content: Text(imageError)));
  }
  return null;
}

Future<void> showBottleFormSheet(BuildContext context,
    {BottleDraft? draft, Bottle? existing}) {
  final state = AppScope.of(context);
  return showAppSheet(
    context,
    title: existing == null ? 'Nuova bottiglia' : 'Modifica bottiglia',
    builder: (_) => _BottleForm(draft: draft, existing: existing, state: state),
  );
}

class _BottleForm extends StatefulWidget {
  final BottleDraft? draft;
  final Bottle? existing;
  final AppState state;
  const _BottleForm({this.draft, this.existing, required this.state});

  @override
  State<_BottleForm> createState() => _BottleFormState();
}

class _BottleFormState extends State<_BottleForm> {
  late final TextEditingController _name;
  late final TextEditingController _denom;
  late final TextEditingController _region;
  late final TextEditingController _vintage;
  late final TextEditingController _notes;
  late final TextEditingController _abv;
  late final TextEditingController _subtype;
  late final String _initialAbv;
  late BottleCategory _category;
  late int _qty;
  bool _compile = false;
  bool _saving = false;
  final _formKey = GlobalKey<FormState>();

  /// Bottiglia di partenza (salvata o da scansione) con l'eventuale scheda.
  late final Bottle? _source =
      widget.existing ?? widget.draft?.toBottle('');

  @override
  void initState() {
    super.initState();
    final s = _source;
    _name = TextEditingController(text: s?.name ?? '');
    _denom = TextEditingController(text: s?.denomination ?? '');
    _region = TextEditingController(text: s?.region ?? '');
    _vintage = TextEditingController(text: s?.vintage ?? '');
    _notes = TextEditingController(text: s?.notes ?? '');
    _initialAbv = s?.abv == null ? '' : abvNumber(s!.abv!);
    _abv = TextEditingController(text: _initialAbv);
    _subtype = TextEditingController(text: s?.subtype ?? '');
    _category = s?.category ?? BottleCategory.wine;
    _qty = widget.existing?.quantity ?? 1;
  }

  @override
  void dispose() {
    _name.dispose();
    _denom.dispose();
    _region.dispose();
    _vintage.dispose();
    _notes.dispose();
    _abv.dispose();
    _subtype.dispose();
    super.dispose();
  }

  Bottle _build(String id) => Bottle(
        id: id,
        name: _name.text.trim(),
        category: _category,
        denomination: _denom.text.trim(),
        region: _region.text.trim(),
        vintage: _vintage.text.trim(),
        quantity: _qty,
        notes: _notes.text.trim(),
        abv: parseAbv(_abv.text),
        subtype: cleanSubtype(_subtype.text),
      );

  /// La scheda resta valida solo se i dati identificativi non sono cambiati.
  BottleDetails? _keptDetails(Bottle b) {
    // Rilegge la dispensa: la scheda può essere arrivata a form aperto.
    final source = widget.state.bottleById(widget.existing?.id ?? '') ?? _source;
    return source != null && source.identityKey == b.identityKey
        ? source.details
        : null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    _saving = true;
    var b = _build(widget.existing?.id ??
        DateTime.now().microsecondsSinceEpoch.toString());
    final kept = _keptDetails(b);
    if (kept != null) b = b.copyWith(details: kept);
    // Campo non toccato: vale la stima arrivata mentre il form era aperto.
    if (_abv.text == _initialAbv) {
      b = b.copyWith(abv: widget.state.bottleById(b.id)?.abv);
    }
    if (_subtype.text == (_source?.subtype ?? '')) {
      b = b.copyWith(subtype: widget.state.bottleById(b.id)?.subtype);
    }
    final state = widget.state;
    final messenger = ScaffoldMessenger.of(context);
    await state.upsertBottle(b);
    if (mounted) Navigator.pop(context);
    if (_compile && kept == null) {
      // In background: la dispensa resta subito utilizzabile.
      await state.generateDetails(b.id);
      final error = state.describeError(b);
      if (error != null && messenger.mounted) {
        final tr = AppStrings.of(messenger.context);
        messenger.showSnackBar(SnackBar(
            content: Text('${tr('Scheda non compilata')}: ${tr(error)}')));
      }
    }
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          onTapOutside: dismissOnTapOutside,
          controller: c,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hasDetails = _keptDetails(_build('')) != null;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextFormField(
              onTapOutside: dismissOnTapOutside,
              controller: _name,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: context.tr('Nome')),
              validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('Inserisci un nome') : null,
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in BottleCategory.values)
                ChoicePill(
                  label: context.tr(c.label),
                  selected: _category == c,
                  color: categoryColor(context, c),
                  onTap: () => setState(() => _category = c),
                ),
            ]),
            _field(_subtype, context.tr('Colore / Sottotipo')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final t in _category.subtypes)
                ChoicePill(
                  label: context.tr(t),
                  selected: _subtype.text.trim().toLowerCase() == t.toLowerCase(),
                  color: categoryColor(context, _category),
                  onTap: () => setState(() => _subtype.text =
                      _subtype.text.trim() == t ? '' : t),
                ),
            ]),
            _field(_denom,
                context.tr(_category == BottleCategory.beer
                    ? 'Stile'
                    : 'Denominazione')),
            _field(_region, context.tr('Territorio / Origine')),
            _field(_vintage, context.tr('Annata')),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextFormField(
                onTapOutside: dismissOnTapOutside,
                controller: _abv,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: context.tr('Gradazione (% vol)'),
                    hintText: context.tr('es. 12.5')),
                validator: (v) {
                  final t = (v ?? '').trim();
                  final ok = t.isEmpty ||
                      (RegExp(r'^\d{1,2}([.,]\d+)?\s*[%°]?$').hasMatch(t) &&
                          parseAbv(t) != null);
                  return ok ? null : context.tr('Scrivi un numero, es. 12.5');
                },
              ),
            ),
            _field(_notes, context.tr('Note')),
            const SizedBox(height: 12),
            Row(children: [
              Text(context.tr('Quantità'), style: sans(weight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                  onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                  icon: const Icon(Icons.remove_circle_outline)),
              Text('$_qty', style: sans(size: 16, weight: FontWeight.w700)),
              IconButton(
                  onPressed: () => setState(() => _qty++),
                  icon: const Icon(Icons.add_circle_outline)),
            ]),
            if (!hasDetails)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _compile,
                onChanged: (v) => setState(() => _compile = v),
                title: Text(context.tr('Compila scheda AI al salvataggio'),
                    style: sans(weight: FontWeight.w600)),
                subtitle: widget.state.settings.hasApiKey
                    ? null
                    : Text(context.tr('Serve la API key Gemini (Impostazioni)'),
                        style: sans(size: 12.5, color: context.colors.textSecondary)),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _save, child: Text(context.tr('Salva in dispensa'))),
          ]),
        ),
    );
  }
}
