import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/theme.dart';
import '../providers/app_provider.dart';
import '../widgets/status_indicator.dart';
import '../widgets/print_log_item.dart';
import '../widgets/battery_optimization_dialog.dart';
import 'qr_scanner_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onReady());
  }

  void _onReady() {
    final provider = context.read<AppProvider>();

    // Wire up unauthorized callback → navigate to setup
    provider.onUnauthorizedCallback = () {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session expired. Please re-enter your token.'),
          backgroundColor: AppTheme.error,
        ),
      );
      Navigator.of(context).pushReplacementNamed('/setup', arguments: true);
    };

    provider.startPolling();

    // Auto-reconnect to saved printer
    if (provider.isPrinterSaved && !provider.isBluetoothConnected) {
      provider.reconnect().catchError((_) {});
    }

    BatteryOptimizationDialog.showIfNeeded(context);
  }

  @override
  void dispose() {
    context.read<AppProvider>().stopPolling();
    super.dispose();
  }

  Future<void> _testPrint() async {
    final provider = context.read<AppProvider>();
    try {
      await provider.testPrint();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Test receipt sent to printer'),
          backgroundColor: AppTheme.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Print failed: $e'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  String _formatDateTime(DateTime dt) {
    final date =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final time =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wendo Printer'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'Settings',
            onPressed: () =>
                Navigator.of(context).pushNamed('/setup', arguments: true),
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return RefreshIndicator(
            onRefresh: () async {
              provider.startPolling();
            },
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16, 16, 16,
                16 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                // ── Status Card ───────────────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                        ),
                        const SizedBox(height: 12),
                        _StatusRow(
                          label: 'Printer',
                          indicator: provider.isBluetoothConnected
                              ? StatusIndicator(
                                  status: IndicatorStatus.online,
                                  label: provider.printerName ?? 'Connected',
                                )
                              : StatusIndicator(
                                  status: provider.isReconnecting
                                      ? IndicatorStatus.warning
                                      : IndicatorStatus.offline,
                                  label: provider.isReconnecting
                                      ? 'Reconnecting...'
                                      : 'Disconnected',
                                ),
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Server',
                          indicator: StatusIndicator(
                            status: provider.isServerReachable
                                ? IndicatorStatus.online
                                : IndicatorStatus.offline,
                            label: provider.isServerReachable
                                ? (provider.branchName ?? 'Connected')
                                : 'Unreachable',
                          ),
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Pending',
                          indicator: StatusIndicator(
                            status: provider.pendingJobCount > 0
                                ? IndicatorStatus.warning
                                : IndicatorStatus.online,
                            label: provider.pendingJobCount == 0
                                ? '0 jobs'
                                : '${provider.pendingJobCount} job${provider.pendingJobCount == 1 ? '' : 's'} waiting',
                          ),
                        ),
                        if (provider.lastPrintTime != null) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 8),
                          Text(
                            'Last printed: ${_formatDateTime(provider.lastPrintTime!)}',
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Action Buttons ────────────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Actions',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primary,
                              ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.print_rounded),
                          label: const Text('Test Print'),
                          onPressed: provider.isBluetoothConnected
                              ? _testPrint
                              : null,
                        ),
                        const SizedBox(height: 8),
                        if (provider.showManualReconnect)
                          ElevatedButton.icon(
                            icon: const Icon(Icons.bluetooth_searching_rounded),
                            label: const Text('Reconnect Printer'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.warning,
                            ),
                            onPressed: () => provider.reconnect(),
                          ),
                        if (provider.showManualReconnect)
                          const SizedBox(height: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.swap_horiz_rounded),
                          label: const Text('Change Printer'),
                          onPressed: () => Navigator.of(context)
                              .pushNamed('/printer-discovery'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('Scan New QR Code'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const QrScannerScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Print Log ─────────────────────────────────────────────
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          children: [
                            Text(
                              'Print Log',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primary,
                                  ),
                            ),
                            const Spacer(),
                            Text(
                              'Last 20',
                              style: TextStyle(
                                  color: Colors.grey[500], fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (provider.printLog.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          child: Row(
                            children: [
                              Icon(Icons.receipt_long_outlined,
                                  color: Colors.grey[400]),
                              const SizedBox(width: 8),
                              Text(
                                'No prints yet',
                                style: TextStyle(color: Colors.grey[500]),
                              ),
                            ],
                          ),
                        )
                      else
                        ...provider.printLog
                            .map((e) => PrintLogItem(entry: e)),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),

                // Disconnected warning banner
                if (!provider.isBluetoothConnected && provider.pendingJobCount > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.warning.withAlpha(30),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.warning),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: AppTheme.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${provider.pendingJobCount} receipt${provider.pendingJobCount == 1 ? '' : 's'} waiting — printer disconnected',
                            style: const TextStyle(
                              color: AppTheme.warning,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final Widget indicator;

  const _StatusRow({required this.label, required this.indicator});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: TextStyle(color: Colors.grey[600], fontSize: 13),
          ),
        ),
        indicator,
      ],
    );
  }
}
