import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import '../models/shelf.dart';

/// Card "Scegli tra queste": invito a fotografare la carta o, se la lista c'è
/// già, il suo riepilogo con Modifica e Svuota.
class ShelfCard extends StatelessWidget {
  final String title, subtitle;

  /// Cosa succede alle altre fonti quando la lista è attiva.
  final String activeNote;
  final ShelfDraft draft;
  final VoidCallback onOpen, onClear;

  const ShelfCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.activeNote,
    required this.draft,
    required this.onOpen,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final active = !draft.isEmpty;
    return Material(
      color: context.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: context.colors.wine.withValues(alpha: active ? 1 : 0.45),
        ),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, 10, active ? 4 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.photo_camera_outlined,
                    color: context.colors.wine,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(title),
                          style: sans(size: 14, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(subtitle),
                          style: sans(
                            size: 12,
                            color: context.colors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (active) ...[
                const SizedBox(height: 10),
                Text(
                  draft.summaryIn(AppStrings.of(context)),
                  style: sans(size: 13.5, weight: FontWeight.w700),
                ),
                if (draft.namesPreview.isNotEmpty)
                  Text(
                    draft.namesPreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sans(size: 12.5),
                  ),
                Text(
                  context.tr(activeNote),
                  style: sans(size: 12, color: context.colors.textSecondary),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: onClear,
                      child: Text(context.tr('Svuota')),
                    ),
                    TextButton(
                      onPressed: onOpen,
                      child: Text(context.tr('Modifica')),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
