import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Horizontal bars for comparing one number across names, largest first.
/// Every bar carries its value, so nothing depends on colour or hovering.
class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.values, required this.unit});

  final List<(String, int)> values;

  /// What the numbers count, such as "students helped".
  final String unit;

  @override
  Widget build(BuildContext context) {
    final largest = values.fold(0, (max, v) => v.$2 > max ? v.$2 : max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, value) in values)
          Tooltip(
            message: '$name: $value $unit',
            child: Semantics(
              label: '$name: $value $unit',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name),
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: largest == 0 ? 0 : value / largest,
                              child: Container(
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: AppColors.teal,
                                  // Rounded at the data end only.
                                  borderRadius: BorderRadius.horizontal(
                                    right: Radius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        SizedBox(
                          width: 40,
                          child: Text('$value', textAlign: TextAlign.end),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
