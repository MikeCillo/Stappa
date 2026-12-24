import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/territories.dart';
import '../core/theme.dart';
import 'app_sheet.dart';
import 'filter_chips.dart';
import 'keyboard.dart';

enum _Section {
  regions('Regioni Italia'),
  provinces('Province'),
  abroad('Estero');

  final String label;
  const _Section(this.label);
}

String _normalize(String s) {
  var t = s.trim().toLowerCase();
  const accents = {
    'à': 'a', 'á': 'a', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i',
    'í': 'i', 'î': 'i', 'ï': 'i', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o',
    'ù': 'u', 'ú': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
  };
  accents.forEach((k, v) => t = t.replaceAll(k, v));
  return t;
}

/// Scelta multipla e ricercabile di regioni, province e zone libere.
/// Ogni modifica è applicata subito tramite [onChanged].
Future<void> showZonePicker(BuildContext context, List<String> selected,
        ValueChanged<List<String>> onChanged) =>
    showAppSheet(
      context,
      title: 'Scegli i territori',
      builder: (_) => _ZonePicker(initial: selected, onChanged: onChanged),
    );

class _ZonePicker extends StatefulWidget {
  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  const _ZonePicker({required this.initial, required this.onChanged});

  @override
  State<_ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends State<_ZonePicker> {
  late final List<String> _selected = [...widget.initial];
  final _search = TextEditingController();
  _Section _section = _Section.regions;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(String zone, bool on) {
    setState(() {
      if (!on) {
        _selected.remove(zone);
      } else if (!_selected.contains(zone)) {
        _selected.add(zone);
      }
    });
    widget.onChanged(List.of(_selected));
  }

  @override
  Widget build(BuildContext context) {
    final query = _normalize(_search.text);
    // Vale sia il nome italiano sia quello tradotto.
    final tr = AppStrings.of(context);
    bool match(String s) =>
        _normalize(s).contains(query) || _normalize(tr(s)).contains(query);
    // La ricerca guarda ovunque; senza, si vede la sezione scelta.
    bool visible(_Section s) => query.isNotEmpty || _section == s;

    final regions = italianRegions.keys.where(match).toList();
    // Cercando una regione compaiono anche le sue province.
    final provinces = [
      for (final e in italianRegions.entries)
        for (final p in e.value)
          if (match(p) || (query.isNotEmpty && match(e.key))) (p, e.key),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final known = {
      ...italianRegions.keys,
      ...italianRegions.values.expand((e) => e),
      ...wineCountries,
      ...beerCountries,
      ...spiritCountries,
    };
    final wine = wineCountries.where(match).toList();
    final beer = beerCountries.where(match).toList();
    final spirits = spiritCountries.where(match).toList();
    final custom =
        _selected.where((z) => !known.contains(z) && match(z)).toList();
    final canAdd = query.isNotEmpty &&
        ![...known, ..._selected]
            .any((z) => _normalize(z) == query || _normalize(tr(z)) == query);

    Widget tile(String zone, [String? sub]) => CheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: context.colors.wine,
          value: _selected.contains(zone),
          onChanged: (v) => _set(zone, v ?? false),
          title: Text(context.tr(zone), style: sans(size: 14, weight: FontWeight.w600)),
          subtitle: sub == null
              ? null
              : Text(context.tr(sub),
                  style: sans(size: 12, color: context.colors.textSecondary)),
        );

    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text(context.tr(t), style: serif(size: 15)),
        );

    final rows = <Widget Function()>[
      if (canAdd)
        () => ListTile(
              leading: Icon(Icons.add_location_alt_outlined,
                  color: context.colors.wine),
              title: Text('${context.tr('Aggiungi')} «${_search.text.trim()}»',
                  style: sans(weight: FontWeight.w700)),
              onTap: () {
                _set(_search.text.trim(), true);
                setState(_search.clear);
              },
            ),
      if (custom.isNotEmpty) () => header('Aggiunte da te'),
      for (final z in custom) () => tile(z),
      if (visible(_Section.regions)) ...[
        if (regions.isNotEmpty) () => header('Regioni'),
        for (final r in regions) () => tile(r),
      ],
      if (visible(_Section.provinces)) ...[
        if (provinces.isNotEmpty) () => header('Province'),
        for (final (p, r) in provinces) () => tile(p, r),
      ],
      if (visible(_Section.abroad)) ...[
        if (wine.isNotEmpty) () => header('Estero & Mondo · Vino'),
        for (final z in wine) () => tile(z),
        if (beer.isNotEmpty) () => header('Estero & Mondo · Birra'),
        for (final z in beer) () => tile(z),
        if (spirits.isNotEmpty) () => header('Estero & Mondo · Distillati & Amari'),
        for (final z in spirits) () => tile(z),
      ],
    ];

    return Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: TextField(
            onTapOutside: dismissOnTapOutside,
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 20),
              hintText: context.tr('Cerca regione, provincia o scrivi una zona'),
            ),
          ),
        ),
        if (query.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final s in _Section.values)
                ChoicePill(
                    label: context.tr(s.label),
                    selected: _section == s,
                    onTap: () => setState(() => _section = s)),
            ]),
          ),
        Flexible(
          child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            // Ogni sezione riparte dall'alto.
            key: ValueKey(query.isEmpty ? _section : null),
            itemCount: rows.length,
            itemBuilder: (_, i) => rows[i](),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_selected.isEmpty
                  ? context.tr('Fatto')
                  : '${context.tr('Fatto')} (${_selected.length})')),
        ),
      ]);
  }
}
