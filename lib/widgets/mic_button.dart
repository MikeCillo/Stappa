import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Pulsante microfono con animazione pulsante mentre ascolta.
class MicButton extends StatefulWidget {
  final bool listening;
  final VoidCallback onPressed;
  const MicButton({super.key, required this.listening, required this.onPressed});

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.listening) _c.repeat();
  }

  @override
  void didUpdateWidget(MicButton old) {
    super.didUpdateWidget(old);
    if (widget.listening && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.listening && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: GestureDetector(
        onTap: widget.onPressed,
        behavior: HitTestBehavior.opaque,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            return Stack(alignment: Alignment.center, children: [
              if (widget.listening)
                Container(
                  width: 40 + 12 * _c.value,
                  height: 40 + 12 * _c.value,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.colors.wine.withValues(alpha: 0.25 * (1 - _c.value)),
                  ),
                ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.listening
                      ? context.colors.wine
                      : context.colors.beerContainer,
                  border: Border.all(
                      color: widget.listening
                          ? context.colors.wine
                          : context.colors.beer.withValues(alpha: 0.6)),
                ),
                child: Icon(widget.listening ? Icons.mic : Icons.mic_none,
                    size: 20,
                    color: widget.listening ? context.colors.onWine : context.colors.wine),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
