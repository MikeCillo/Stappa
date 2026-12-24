import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../app_state.dart';
import '../core/theme.dart';

enum ListenStyle { icon, text, outlined }

/// 🔊 / ⏹ legato allo stato di lettura dell'elemento [id].
class ListenButton extends StatelessWidget {
  final String id;
  final String Function() text;
  final ListenStyle style;
  final String label;

  const ListenButton({
    super.key,
    required this.id,
    required this.text,
    this.style = ListenStyle.icon,
    this.label = 'Ascolta',
  });

  @override
  Widget build(BuildContext context) {
    final tts = AppScope.of(context).tts;
    return ListenableBuilder(
      listenable: tts,
      builder: (context, _) {
        final playing = tts.speakingId == id;
        final icon = Icon(
            playing ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
            size: 20);
        final caption = Text(context.tr(playing ? 'Ferma' : label));
        Future<void> onPressed() async {
          final messenger = ScaffoldMessenger.of(context);
          final error = context
              .tr('Lettura vocale non disponibile su questo dispositivo.');
          if (!await tts.toggle(id, text())) {
            messenger.showSnackBar(SnackBar(content: Text(error)));
          }
        }

        return switch (style) {
          ListenStyle.icon => IconButton(
              tooltip: context.tr(playing ? 'Ferma' : label),
              visualDensity: VisualDensity.compact,
              color: context.colors.wine,
              onPressed: onPressed,
              icon: icon),
          ListenStyle.text => TextButton.icon(
              onPressed: onPressed, icon: icon, label: caption),
          ListenStyle.outlined => OutlinedButton.icon(
              onPressed: onPressed, icon: icon, label: caption),
        };
      },
    );
  }
}
