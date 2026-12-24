import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/theme.dart';

/// Chiude la tastiera, ovunque sia il focus.
void dismissKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Da usare come `onTapOutside` sui campi di testo.
void dismissOnTapOutside(PointerDownEvent _) => dismissKeyboard();

/// Un tocco su uno spazio vuoto chiude la tastiera. I pulsanti e i chip
/// continuano a ricevere i loro tocchi.
class KeyboardDismisser extends StatelessWidget {
  final Widget child;
  const KeyboardDismisser({super.key, required this.child});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: dismissKeyboard,
        child: child,
      );
}

/// "Fatto" visibile finché il campo ha il focus: sulle tastiere iOS dei campi
/// a più righe non c'è un tasto per chiuderle.
class KeyboardDoneButton extends StatelessWidget {
  final FocusNode focusNode;
  const KeyboardDoneButton({super.key, required this.focusNode});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: focusNode,
        builder: (_, _) => !focusNode.hasFocus
            ? const SizedBox.shrink()
            // Nella regione del campo: il tocco non è "fuori" e non sparisce
            // prima di essere registrato.
            : TextFieldTapRegion(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: dismissKeyboard,
                    style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
                    icon: const Icon(Icons.keyboard_hide_outlined, size: 20),
                    label: Text(context.tr('Fatto'),
                        style: sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: context.colors.wine)),
                  ),
                ),
              ),
      );
}
