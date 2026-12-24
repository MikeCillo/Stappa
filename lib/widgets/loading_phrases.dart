import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../core/constants.dart';
import '../core/theme.dart';

/// Stato di caricamento elegante con micro-frasi rotanti.
class LoadingPhrases extends StatefulWidget {
  const LoadingPhrases({super.key});

  @override
  State<LoadingPhrases> createState() => _LoadingPhrasesState();
}

class _LoadingPhrasesState extends State<LoadingPhrases> {
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (mounted) setState(() => _i = (_i + 1) % AppConstants.loadingPhrases.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: context.colors.wine)),
        const SizedBox(height: 24),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: Text(context.tr(AppConstants.loadingPhrases[_i]),
              key: ValueKey(_i),
              textAlign: TextAlign.center,
              style: serif(size: 18, weight: FontWeight.w500, color: context.colors.textSecondary)),
        ),
      ]),
    );
  }
}
