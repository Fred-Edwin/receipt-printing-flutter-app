import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/theme.dart';
import '../config/app_config.dart';
import '../providers/app_provider.dart';

class PrinterDiscoveryScreen extends StatefulWidget {
  const PrinterDiscoveryScreen({super.key});

  @override
  State<PrinterDiscoveryScreen> createState() => _PrinterDiscoveryScreenState();
}

class _PrinterDiscoveryScreenState extends State<PrinterDiscoveryScreen>
    with SingleTickerProviderStateMixin {
  String? _connectingMac;
  bool _bluetoothOff = false;
  int _scanSecondsLeft = 0;
  Timer? _countdownTimer;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _checkAndScan();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkAndScan() async {
    await _requestPermissions();
    if (!mounted) return;

    bool enabled = false;
    try {
      enabled = await context.read<AppProvider>().isBluetoothEnabled();
    } catch (_) {
      enabled = false;
    }

    if (!mounted) return;

    if (!enabled) {
      setState(() => _bluetoothOff = true);
      return;
    }

    setState(() => _bluetoothOff = false);
    _startScan();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
  }

  void _startScan() {
    _countdownTimer?.cancel();
    setState(() => _scanSecondsLeft = AppConfig.scanTimeoutSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _scanSecondsLeft = (_scanSecondsLeft - 1).clamp(0, 99));
      if (_scanSecondsLeft == 0) t.cancel();
    });
    context.read<AppProvider>().startScan();
  }

  Future<void> _connectTo(BluetoothDevice device) async {
    setState(() => _connectingMac = device.address);
    try {
      await context.read<AppProvider>().connectToPrinter(device);
      if (!mounted) return;
      // Pop all routes back to root — _AppRouter will render HomeScreen
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not connect. Is the printer powered on?'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _connectingMac = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Find Your Printer'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings_rounded),
                tooltip: 'Settings',
                onPressed: () => Navigator.of(context)
                    .pushNamed('/setup', arguments: true),
              ),
            ],
          ),
          bottomNavigationBar: _BottomBar(
            isScanning: provider.isScanning,
            onScan: _checkAndScan,
          ),
          body: Column(
            children: [
              // Bluetooth-off banner
              if (_bluetoothOff) _BluetoothOffBanner(onRetry: _checkAndScan),

              // Scanning header
              if (provider.isScanning) _ScanningHeader(
                secondsLeft: _scanSecondsLeft,
                pulseController: _pulseController,
              ),

              Expanded(
                child: provider.isScanning &&
                        provider.pairedDevices.isEmpty &&
                        provider.discoveredDevices.isEmpty
                    ? const _SearchingPlaceholder()
                    : ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          if (provider.pairedDevices.isNotEmpty) ...[
                            _SectionHeader(
                              label: 'Paired Devices',
                              count: provider.pairedDevices.length,
                            ),
                            ...provider.pairedDevices.map(
                              (d) => _DeviceTile(
                                device: d,
                                isPaired: true,
                                isConnecting: _connectingMac == d.address,
                                onTap: () => _connectTo(d),
                              ),
                            ),
                          ],
                          if (provider.discoveredDevices.isNotEmpty) ...[
                            _SectionHeader(
                              label: 'Nearby Devices',
                              count: provider.discoveredDevices.length,
                            ),
                            ...provider.discoveredDevices.map(
                              (d) => _DeviceTile(
                                device: d,
                                isPaired: false,
                                isConnecting: _connectingMac == d.address,
                                onTap: () => _connectTo(d),
                              ),
                            ),
                          ],
                          if (provider.pairedDevices.isEmpty &&
                              provider.discoveredDevices.isEmpty &&
                              !provider.isScanning)
                            const _EmptyState(),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _BluetoothOffBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const _BluetoothOffBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.warning.withAlpha(25),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warning),
      ),
      child: Row(
        children: [
          const Icon(Icons.bluetooth_disabled_rounded, color: AppTheme.warning),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Bluetooth is off. Enable it in Settings then tap Retry.',
              style: TextStyle(color: AppTheme.warning, fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry', style: TextStyle(color: AppTheme.warning)),
          ),
        ],
      ),
    );
  }
}

class _ScanningHeader extends StatelessWidget {
  final int secondsLeft;
  final AnimationController pulseController;

  const _ScanningHeader({
    required this.secondsLeft,
    required this.pulseController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.primary.withAlpha(10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: pulseController,
            builder: (_, __) => Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: AppTheme.primary
                    .withAlpha((100 + (pulseController.value * 155)).toInt()),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            'Scanning for devices',
            style: TextStyle(
              color: AppTheme.primary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          if (secondsLeft > 0)
            Text(
              '${secondsLeft}s',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _SearchingPlaceholder extends StatelessWidget {
  const _SearchingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bluetooth_searching_rounded,
              size: 64, color: AppTheme.primary.withAlpha(120)),
          const SizedBox(height: 16),
          Text(
            'Searching nearby...',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.primary.withAlpha(180),
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Make sure your printer is powered on.',
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;
  const _SectionHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        '$label ($count)',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppTheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final BluetoothDevice device;
  final bool isPaired;
  final bool isConnecting;
  final VoidCallback onTap;

  const _DeviceTile({
    required this.device,
    required this.isPaired,
    required this.isConnecting,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppTheme.primary.withAlpha(isPaired ? 30 : 15),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.print_rounded,
          color: AppTheme.primary.withAlpha(isPaired ? 255 : 180),
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              device.name ?? 'Unknown Device',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (isPaired)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.success.withAlpha(25),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppTheme.success.withAlpha(100)),
              ),
              child: const Text(
                'Paired',
                style: TextStyle(
                  color: AppTheme.success,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      subtitle: Text(
        device.address,
        style: TextStyle(color: Colors.grey[600], fontSize: 12),
      ),
      trailing: isConnecting
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.primary,
              ),
            )
          : const Icon(Icons.chevron_right_rounded, color: AppTheme.primary),
      onTap: isConnecting ? null : onTap,
    );
  }
}

class _BottomBar extends StatelessWidget {
  final bool isScanning;
  final VoidCallback onScan;

  const _BottomBar({required this.isScanning, required this.onScan});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(20),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: isScanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.bluetooth_searching_rounded),
            label: Text(isScanning ? 'Scanning...' : 'Scan Again'),
            onPressed: isScanning ? null : onScan,
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Icon(Icons.bluetooth_disabled_rounded,
              size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No devices found',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            'Make sure your printer is on and in range, then tap Scan Again.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),
        ],
      ),
    );
  }
}
