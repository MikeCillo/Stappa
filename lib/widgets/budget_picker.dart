import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import 'filter_chips.dart';
import 'keyboard.dart';

/// Prezzo massimo in €: chip a scelta singola e un campo "Altro €".
class BudgetPicker extends StatefulWidget {
  /// null = libero.
  final double? value;
  final ValueChanged<double?> onChanged;

  const BudgetPicker({super.key, required this.value, required this.onChanged});

  static const presets = <double?>[null, 10, 15, 25, 35, 50, 80];

  /// "18", "18,50"; null se vuoto, zero o non valido.
  static double? parse(String text) {
    final v = double.tryParse(text.trim().replaceAll(',', '.'));
    return v != null && v > 0 && v.isFinite ? v : null;
  }

  @override
  State<BudgetPicker> createState() => _BudgetPickerState();
}

class _BudgetPickerState extends State<BudgetPicker> {
  late final _custom = TextEditingController(text: _customText(widget.value));

  /// Il campo mostra solo i valori che non hanno già un chip.
  static String _customText(double? v) => BudgetPicker.presets.contains(v)
      ? ''
      : (v == v!.roundToDouble() ? '${v.round()}' : '$v'.replaceAll('.', ','));

  @override
  void didUpdateWidget(BudgetPicker old) {
    super.didUpdateWidget(old);
    // Non riscrive ciò che si sta digitando, solo i cambi arrivati da fuori.
    if (BudgetPicker.parse(_custom.text) != widget.value) {
      _custom.text = _customText(widget.value);
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final v in BudgetPicker.presets)
        ChoicePill(
          label: v == null ? context.tr('Libero') : 'Max ${v.round()}€',
          selected: widget.value == v,
          onTap: () {
            _custom.clear();
            FocusScope.of(context).unfocus();
            widget.onChanged(v);
          },
        ),
      SizedBox(
        width: 104,
        child: TextField(
          onTapOutside: dismissOnTapOutside,
          controller: _custom,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            LengthLimitingTextInputFormatter(7),
          ],
          style: sans(size: 13),
          decoration: InputDecoration(
              isDense: true, hintText: context.tr('Altro €')),
          onChanged: (v) => widget.onChanged(BudgetPicker.parse(v)),
        ),
      ),
    ],
  );
}
