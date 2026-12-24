import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';
import '../models/shelf.dart';
import '../services/image_service.dart';
import '../services/voice_service.dart';
import 'app_sheet.dart';
import 'filter_chips.dart';
import 'keyboard.dart';
import 'mic_button.dart';
import 'photo_source_sheet.dart';

/// Pannello "Scegli tra queste": modifica direttamente [draft].
///
/// [types] sono i chip Colore / Tipologia; [warnings] segnala le voci che
/// superano i limiti scelti in Home.
Future<void> showShelfSheet(
  BuildContext context,
  ShelfDraft draft, {
  String title = 'Scegli tra queste',
  String hint = 'Es. Vermentino Argiolas',
  List<String> types = ShelfItem.mealTypes,
  List<String> Function(ShelfItem)? warnings,
}) => showAppSheet(
  context,
  title: title,
  builder: (_) => _ShelfSheet(draft, hint, types, warnings),
);

/// Cifre con al più un separatore decimale, virgola o punto.
TextInputFormatter _decimal(int digits) {
  final valid = RegExp('^\\d{0,$digits}([.,]\\d{0,2})?\$');
  return TextInputFormatter.withFunction(
      (old, next) => valid.hasMatch(next.text) ? next : old);
}

class _ShelfSheet extends StatefulWidget {
  final ShelfDraft draft;
  final String hint;
  final List<String> types;
  final List<String> Function(ShelfItem)? warnings;
  const _ShelfSheet(this.draft, this.hint, this.types, this.warnings);

  @override
  State<_ShelfSheet> createState() => _ShelfSheetState();
}

class _ShelfSheetState extends State<_ShelfSheet> {
  late final _name = TextEditingController(text: widget.draft.pendingName);
  late final _price = TextEditingController(text: widget.draft.pendingPrice);
  late final _abv = TextEditingController(text: widget.draft.pendingAbv);
  final _nameFocus = FocusNode();
  final _voice = VoiceService();
  bool _listening = false;
  bool _picking = false;
  int _session = 0; // scarta i risultati vocali arrivati in ritardo
  String? _error;

  ShelfDraft get _draft => widget.draft;

  @override
  void dispose() {
    _session++;
    if (_listening) _voice.cancel();
    _name.dispose();
    _price.dispose();
    _abv.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    final source = await pickPhotoSource(context);
    if (source == null || !mounted) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final free = ShelfDraft.maxPhotos - _draft.photos.length;
      if (source == ImageSource.gallery) {
        _draft.photos.addAll(await ImageService.pickMany(free));
      } else {
        final img = await ImageService.pick(source);
        if (img != null) _draft.photos.add(img);
      }
    } catch (_) {
      _error = 'Impossibile acquisire l\'immagine.';
    }
    if (mounted) setState(() => _picking = false);
  }

  Future<void> _stopMic() async {
    _session++;
    if (!_listening) return;
    setState(() => _listening = false);
    await _voice.stop();
  }

  Future<void> _toggleMic() async {
    if (_listening) return _stopMic();
    AppScope.of(context).tts.stop();
    final locale = AppStrings.of(context).language.sttLocale;
    void ended() {
      if (mounted) setState(() => _listening = false);
    }

    final ok = await _voice.init(
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') ended();
      },
      onError: (_) => ended(),
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _error =
          'Microfono non disponibile: concedi il permesso o scrivi a mano.');
      return;
    }
    final session = ++_session;
    final before = _name.text.trim();
    final started = await _voice.start(
        localeId: locale, (words, _) {
      if (!mounted || session != _session) return;
      final joined = before.isEmpty ? words : '$before $words';
      _draft.pendingName = joined;
      setState(() => _name.text = joined);
    });
    if (mounted) setState(() => _listening = started);
  }

  /// Riporta nei campi ciò che dice la bozza.
  void _syncFields() {
    _name.text = _draft.pendingName;
    _price.text = _draft.pendingPrice;
    _abv.text = _draft.pendingAbv;
  }

  void _commit() {
    if (_draft.pendingItem == null) return;
    _stopMic();
    // Se si stava scrivendo, si resta sul nome per la bottiglia successiva.
    final typing = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
    setState(() {
      _draft.commitPending();
      _syncFields();
    });
    if (typing) _nameFocus.requestFocus();
  }

  void _edit(int i) {
    _stopMic();
    setState(() {
      _draft.edit(i);
      _syncFields();
    });
    _nameFocus.requestFocus();
  }

  void _remove(int i) => setState(() {
        _draft.removeAt(i);
        _syncFields();
      });

  Widget _numberField(TextEditingController c, String label, int digits,
          ValueChanged<String> onChanged,
          {required int flex}) =>
      Expanded(
        flex: flex,
        child: TextField(
          onTapOutside: dismissOnTapOutside,
          controller: c,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          inputFormatters: [_decimal(digits)],
          style: sans(size: 14),
          decoration: InputDecoration(isDense: true, labelText: label),
        ),
      );

  /// Modulo di una bottiglia. Nella regione dei campi: toccare chip e
  /// pulsanti non chiude la tastiera, così l'inserimento resta rapido.
  Widget _composer() => TextFieldTapRegion(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('shelf-name'),
                onTapOutside: dismissOnTapOutside,
                controller: _name,
                focusNode: _nameFocus,
                onChanged: (v) => setState(() => _draft.pendingName = v),
                onSubmitted: (_) => _commit(),
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.words,
                style: sans(size: 14),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: context.tr('Nome bottiglia / etichetta'),
                  hintText: context.tr(widget.hint),
                ),
              ),
            ),
            MicButton(listening: _listening, onPressed: _toggleMic),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _numberField(_price, context.tr('Prezzo (€)'), 4, (v) => _draft.pendingPrice = v,
                flex: 2),
            const SizedBox(width: 10),
            _numberField(_abv, context.tr('Gradazione (% vol)'), 2, (v) => _draft.pendingAbv = v,
                flex: 3),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: SingleChildScrollView(
              key: const ValueKey('shelf-types'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in widget.types) ...[
                  ChoicePill(
                      label: context.tr(t),
                      selected: _draft.pendingType == t,
                      onTap: () => setState(() => _draft.pendingType =
                          _draft.pendingType == t ? null : t)),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: _draft.pendingItem == null ? null : _commit,
            style: OutlinedButton.styleFrom(foregroundColor: context.colors.wine),
            child: Text(_draft.editing == null
                ? context.tr('+ Aggiungi alla lista')
                : context.tr('Salva modifica')),
          ),
        ]),
      );

  Widget _card(int i) {
    final item = _draft.items[i];
    final warnings = widget.warnings?.call(item) ?? const <String>[];
    return Container(
      key: ValueKey('shelf-item-$i'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 4, 0, 8),
      decoration: BoxDecoration(
        color: context.colors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: _draft.editing == i ? context.colors.wine : context.colors.border),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            Text(item.name, style: sans(size: 14, weight: FontWeight.w700)),
            if (item.badges.isNotEmpty || warnings.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final b in item.badges)
                  TypeBadge(label: context.tr(b), color: context.colors.textSecondary),
                for (final w in warnings)
                  TypeBadge(
                      label: context.tr(w),
                      color: context.colors.beer,
                      icon: Icons.warning_amber_rounded),
              ]),
            ],
          ]),
        ),
        IconButton(
            tooltip: context.tr('Modifica'),
            onPressed: () => _edit(i),
            icon: const Icon(Icons.edit_outlined, size: 20)),
        IconButton(
            tooltip: context.tr('Elimina'),
            onPressed: () => _remove(i),
            icon: const Icon(Icons.close, size: 20)),
      ]),
    );
  }

  Widget _thumb(int i) => Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(_draft.photos[i].bytes,
              width: 84, height: 84, fit: BoxFit.cover),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton.filled(
            tooltip: context.tr('Rimuovi foto'),
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(backgroundColor:
                Theme.of(context).colorScheme.scrim.withValues(alpha: 0.54)),
            icon: Icon(Icons.close, size: 14, color: AppColors.light.surface),
            onPressed: () => setState(() => _draft.photos.removeAt(i)),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  context.tr('Scaffale, carta del ristorante o ciò che hai davanti. La lista è momentanea: non finisce in dispensa.'),
                  style: sans(size: 13, color: context.colors.textSecondary)),
              const SizedBox(height: 16),
              Text(context.tr('Foto (fino a {n})', {'n': ShelfDraft.maxPhotos}),
                  style: serif(size: 15)),
              const SizedBox(height: 8),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < _draft.photos.length; i++) _thumb(i),
                if (_draft.photos.length < ShelfDraft.maxPhotos)
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: OutlinedButton(
                      onPressed: _picking ? null : _addPhotos,
                      style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero),
                      child: _picking
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : Icon(Icons.add_a_photo_outlined,
                              semanticLabel: context.tr('Aggiungi foto')),
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              Text(context.tr('Aggiungi bottiglia a mano'), style: serif(size: 15)),
              const SizedBox(height: 8),
              _composer(),
              for (var i = 0; i < _draft.items.length; i++) _card(i),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(context.tr(_error!), style: sans(size: 13, color: context.colors.wine)),
              ],
              const SizedBox(height: 18),
              FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.tr('Fatto'))),
            ]),
    );
  }
}
