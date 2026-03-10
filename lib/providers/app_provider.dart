import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../config/app_config.dart';
import '../models/print_job.dart';
import '../services/api_service.dart';
import '../services/bluetooth_service.dart';
import '../services/polling_service.dart';
import '../services/printer_service.dart';

class AppProvider extends ChangeNotifier {
  // Config
  String? apiUrl;
  String? stationToken;
  String? printerMac;
  String? printerName;
  String? branchName;

  // Status
  bool isBluetoothConnected = false;
  bool isServerReachable = false;
  int pendingJobCount = 0;
  DateTime? lastPrintTime;
  bool isReconnecting = false;
  bool showManualReconnect = false;

  // Print log (last 20)
  List<PrintLogEntry> printLog = [];

  // Discovery
  List<BluetoothDevice> pairedDevices = [];
  List<BluetoothDevice> discoveredDevices = [];
  bool isScanning = false;

  // Services
  late final BluetoothService _btService;
  late final PrinterService _printerService;
  PollingService? _pollingService;

  bool _initialized = false;
  bool get isConfigured => apiUrl != null && stationToken != null;
  bool get isPrinterSaved => printerMac != null;

  AppProvider() {
    _btService = BluetoothService();
    _printerService = PrinterService();
    _btService.stateStream.listen(_onBtStateChanged);
  }

  void _onBtStateChanged(BluetoothConnectionState state) {
    isBluetoothConnected = state == BluetoothConnectionState.connected;
    isReconnecting = state == BluetoothConnectionState.reconnecting;
    showManualReconnect = state == BluetoothConnectionState.disconnected &&
        !isReconnecting;
    notifyListeners();
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    apiUrl = prefs.getString(AppConfig.prefApiUrl);
    stationToken = prefs.getString(AppConfig.prefStationToken);
    printerMac = prefs.getString(AppConfig.prefPrinterMac);
    printerName = prefs.getString(AppConfig.prefPrinterName);
    _btService.setPreferredDevice(printerMac);
    notifyListeners();
  }

  Future<void> saveConfig({
    required String url,
    required String token,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.prefApiUrl, url);
    await prefs.setString(AppConfig.prefStationToken, token);
    apiUrl = url;
    stationToken = token;
    notifyListeners();
  }

  Future<void> savePrinter({
    required String mac,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.prefPrinterMac, mac);
    await prefs.setString(AppConfig.prefPrinterName, name);
    printerMac = mac;
    printerName = name;
    _btService.setPreferredDevice(mac);
    notifyListeners();
  }

  // ── Bluetooth ──────────────────────────────────────────────────────────

  Future<bool> isBluetoothEnabled() => _btService.isBluetoothEnabled();

  Future<void> startScan() async {
    isScanning = true;
    pairedDevices = [];
    discoveredDevices = [];
    notifyListeners();

    pairedDevices = await _btService.getBondedDevices();
    notifyListeners();

    await _btService.discoverDevices(
      onDeviceFound: (device) {
        if (!discoveredDevices.any((d) => d.address == device.address)) {
          discoveredDevices.add(device);
          notifyListeners();
        }
      },
    );

    isScanning = false;
    notifyListeners();
  }

  void stopScan() {
    isScanning = false;
    notifyListeners();
  }

  Future<void> connectToPrinter(BluetoothDevice device) async {
    await _btService.connect(device.address);
    await savePrinter(mac: device.address, name: device.name ?? device.address);
  }

  Future<void> reconnect() async {
    showManualReconnect = false;
    notifyListeners();
    await _btService.reconnectManually();
  }

  Future<void> disconnectPrinter() async {
    await _btService.disconnect();
  }

  // ── Polling ────────────────────────────────────────────────────────────

  void startPolling() {
    if (apiUrl == null || stationToken == null) return;
    _pollingService?.dispose();
    _pollingService = PollingService(
      api: ApiService(baseUrl: apiUrl!, token: stationToken!),
      bluetooth: _btService,
      printer: _printerService,
      onJobCompleted: _onJobCompleted,
      onPendingWhileDisconnected: _onPendingWhileDisconnected,
      onBranchNameUpdated: _onBranchNameUpdated,
      onUnauthorized: _onUnauthorized,
      onServerStatusChanged: _onServerStatusChanged,
    );
    _pollingService!.start();
  }

  void stopPolling() {
    _pollingService?.stop();
  }

  void _onJobCompleted(PrintLogEntry entry) {
    printLog.insert(0, entry);
    if (printLog.length > AppConfig.maxPrintLogEntries) {
      printLog = printLog.sublist(0, AppConfig.maxPrintLogEntries);
    }
    if (entry.success) {
      lastPrintTime = entry.timestamp;
      pendingJobCount = (pendingJobCount - 1).clamp(0, 999);
    }
    notifyListeners();
  }

  void _onPendingWhileDisconnected(int count) {
    pendingJobCount = count;
    notifyListeners();
  }

  void _onBranchNameUpdated(String name) {
    branchName = name;
    notifyListeners();
  }

  void _onServerStatusChanged(bool reachable) {
    if (isServerReachable != reachable) {
      isServerReachable = reachable;
      notifyListeners();
    }
  }

  // Called by navigator when 401 happens
  VoidCallback? onUnauthorizedCallback;

  void _onUnauthorized() {
    isServerReachable = false;
    notifyListeners();
    onUnauthorizedCallback?.call();
  }

  // ── Test print ─────────────────────────────────────────────────────────

  Future<void> testPrint() async {
    if (!isBluetoothConnected) throw Exception('Printer not connected');
    final bytes = _printerService.generateTestReceipt();
    await _btService.sendBytes(bytes);
  }

  // ── Heartbeat test (setup screen) ──────────────────────────────────────

  Future<String> testConnection(String url, String token) async {
    final api = ApiService(baseUrl: url, token: token);
    final result = await api.sendHeartbeat();
    return result.branchName;
  }

  @override
  void dispose() {
    _pollingService?.dispose();
    _btService.dispose();
    super.dispose();
  }
}
