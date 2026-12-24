import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/bottle.dart';
import 'filter_chips.dart';

Color categoryColor(BuildContext context, BottleCategory c) => switch (c) {
      BottleCategory.beer ||
      BottleCategory.amaro ||
      BottleCategory.spirit =>
        context.colors.beer,
      _ => context.colors.wine,
    };

/// Gradazione ben visibile.
class AbvBadge extends StatelessWidget {
  final String abv;
  const AbvBadge(this.abv, {super.key});

  @override
  Widget build(BuildContext context) =>
      TypeBadge(label: abv, color: context.colors.text);
}
