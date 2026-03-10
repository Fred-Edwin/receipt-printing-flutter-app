import 'package:flutter/material.dart';
import '../config/theme.dart';

enum IndicatorStatus { online, offline, warning }

class StatusIndicator extends StatelessWidget {
  final IndicatorStatus status;
  final String label;
  final double dotSize;

  const StatusIndicator({
    super.key,
    required this.status,
    required this.label,
    this.dotSize = 10,
  });

  Color get _color => switch (status) {
        IndicatorStatus.online => AppTheme.success,
        IndicatorStatus.offline => AppTheme.error,
        IndicatorStatus.warning => AppTheme.warning,
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(
            color: _color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _color.withAlpha(100),
                blurRadius: 4,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}
