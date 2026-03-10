import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/theme.dart';

class BatteryOptimizationDialog extends StatelessWidget {
  const BatteryOptimizationDialog({super.key});

  static Future<void> showIfNeeded(BuildContext context) async {
    final status = await Permission.ignoreBatteryOptimizations.status;
    if (status.isGranted) return;
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const BatteryOptimizationDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Keep App Running'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'To receive print jobs in the background, exclude this app from battery optimization.',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
            _InstructionTile(
              brand: 'Samsung',
              steps: 'Settings → Battery → App power management → '
                  '"Unmonitored apps" → add Wendo Printer',
            ),
            _InstructionTile(
              brand: 'Xiaomi',
              steps: 'Settings → Battery & performance → App battery saver → '
                  'Wendo Printer → "No restrictions"',
            ),
            _InstructionTile(
              brand: 'Huawei',
              steps: 'Settings → Battery → App launch → '
                  'Wendo Printer → toggle off "Manage automatically"',
            ),
            _InstructionTile(
              brand: 'Other',
              steps: 'Settings → Battery → Battery optimization → '
                  'find Wendo Printer → "Don\'t optimize"',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Later'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.battery_saver_outlined, size: 18),
          label: const Text('Open Settings'),
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          onPressed: () async {
            await Permission.ignoreBatteryOptimizations.request();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

class _InstructionTile extends StatelessWidget {
  final String brand;
  final String steps;

  const _InstructionTile({required this.brand, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              brand,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(steps, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
