import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Stesso peso da selezionati e non: se il testo cambiasse larghezza, il
/// `Wrap` andrebbe a capo diversamente e i chip si sposterebbero sotto il dito.
/// La selezione si vede da colore, fondo e bordo.
const _chipWeight = FontWeight.w600;

/// Chip toggle (on/off) con eventuale badge numerico.
class ToggleFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool> onChanged;
  final int? badge;
  final Color? color;
  final IconData? icon;

  const ToggleFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onChanged,
    this.badge,
    this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.wine;
    return FilterChip(
      selected: selected,
      onSelected: onChanged,
      selectedColor: c.withValues(alpha: 0.12),
      side: BorderSide(color: selected ? c : context.colors.border),
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: selected ? c : context.colors.textSecondary),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: sans(
                  size: 13,
                  weight: _chipWeight,
                  color: selected ? c : context.colors.text)),
        ),
        if (badge != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
                color: context.colors.green, borderRadius: BorderRadius.circular(10)),
            child: Text('$badge',
                style: sans(size: 11, weight: FontWeight.w700, color: context.colors.surface)),
          ),
        ],
      ]),
    );
  }
}

/// Chip a scelta singola.
class ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  /// Contatore mostrato accanto all'etichetta.
  final int? count;
  const ChoicePill(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.color,
      this.count});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.wine;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: c.withValues(alpha: 0.12),
      side: BorderSide(color: selected ? c : context.colors.border),
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(label,
              style: sans(
                  size: 13,
                  weight: _chipWeight,
                  color: selected ? c : context.colors.text)),
        ),
        if (count != null) ...[
          const SizedBox(width: 6),
          Text('$count',
              style: sans(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: context.colors.textSecondary)),
        ],
      ]),
    );
  }
}

class TypeBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const TypeBadge({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          // Va a capo invece di tagliarsi con testi lunghi o ingranditi.
          Flexible(
              child: Text(label,
                  style: sans(
                      size: 11.5, weight: FontWeight.w700, color: color))),
        ]),
      );
}
