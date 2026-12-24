import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';
import 'keyboard.dart';

/// Unico modo di aprire un foglio: sempre richiudibile con la X, lo swipe
/// sull'intestazione o un tocco fuori, e mai sotto la Dynamic Island.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isDismissible: true,
  enableDrag: true,
  isScrollControlled: true,
  backgroundColor: context.colors.surface,
  clipBehavior: Clip.antiAlias,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
      ),
      child: SafeArea(
        top: false,
        child: KeyboardDismisser(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Fuori dallo scroll: resta visibile e si può trascinare.
              SafeArea(bottom: false, child: _SheetHeader(title)),
              Flexible(child: Builder(builder: builder)),
            ],
          ),
        ),
      ),
    ),
  ),
);

class _SheetHeader extends StatelessWidget {
  final String title;
  const _SheetHeader(this.title);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.colors.border)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: context.colors.border,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: serif(size: 17, weight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: context.tr('Chiudi'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: context.colors.text),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
