import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import 'zone_picker_sheet.dart';

/// Filtro territorio della Home: toggle e, se attivo, le zone scelte.
class TerritorySection extends StatelessWidget {
  final bool enabled;
  final bool locating;
  final List<String> zones;
  final ValueChanged<bool> onToggle;
  final ValueChanged<List<String>> onChanged;
  final VoidCallback onGps;
  final String title;
  final String offText;

  /// Scorciatoia che copia le zone del pasto; null se non disponibile.
  final VoidCallback? onUseMealZones;

  const TerritorySection({
    super.key,
    required this.enabled,
    required this.locating,
    required this.zones,
    required this.onToggle,
    required this.onChanged,
    required this.onGps,
    this.title = '📍 Filtra per territorio',
    this.offText = 'Tutte le regioni · Nessun limite geografico',
    this.onUseMealZones,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: context.colors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: context.colors.border)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              onChanged: onToggle,
              title: Text(context.tr(title),
                  style: sans(size: 14, weight: FontWeight.w700)),
              subtitle: Text(
                  context.tr(!enabled
                      ? offText
                      : zones.isEmpty
                          ? 'Nessuna zona scelta: per ora nessun limite'
                          : 'Solo dalle zone scelte'),
                  style: sans(size: 12, color: context.colors.textSecondary)),
            ),
            if (enabled) ...[
              if (zones.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final z in zones)
                      InputChip(
                        label: Text(context.tr(z),
                            overflow: TextOverflow.ellipsis,
                            style: sans(size: 13, weight: FontWeight.w600)),
                        deleteButtonTooltipMessage:
                            '${context.tr('Rimuovi')} ${context.tr(z)}',
                        onDeleted: () =>
                            onChanged(zones.where((e) => e != z).toList()),
                      ),
                  ]),
                ),
              Wrap(spacing: 8, children: [
                if (onUseMealZones != null)
                  TextButton.icon(
                    onPressed: onUseMealZones,
                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                    label: Text(context.tr('Usa stesse zone del pasto')),
                  ),
                TextButton.icon(
                  onPressed: () => showZonePicker(context, zones, onChanged),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(context.tr('Aggiungi regioni / province')),
                ),
                TextButton.icon(
                  onPressed: locating ? null : onGps,
                  icon: locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location, size: 18),
                  label: const Text('GPS'),
                ),
              ]),
              const SizedBox(height: 4),
            ],
          ]),
        ),
      );
}
