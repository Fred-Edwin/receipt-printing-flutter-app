import 'dart:async';
import '../config/app_config.dart';
import '../models/print_job.dart';
import 'api_service.dart';
import 'bluetooth_service.dart';
import 'printer_service.dart';

typedef OnJobCompleted = void Function(PrintLogEntry entry);
typedef OnPendingWhileDisconnected = void Function(int count);
typedef OnBranchNameUpdated = void Function(String branchName);
typedef OnUnauthorized = void Function();
typedef OnServerStatusChanged = void Function(bool reachable);

class PollingService {
  final ApiService _api;
  final BluetoothService _bluetooth;
  final PrinterService _printer;

  final OnJobCompleted onJobCompleted;
  final OnPendingWhileDisconnected onPendingWhileDisconnected;
  final OnBranchNameUpdated onBranchNameUpdated;
  final OnUnauthorized onUnauthorized;
  final OnServerStatusChanged onServerStatusChanged;

  Timer? _pollTimer;
  Timer? _heartbeatTimer;
  bool _processingJobs = false;

  PollingService({
    required ApiService api,
    required BluetoothService bluetooth,
    required PrinterService printer,
    required this.onJobCompleted,
    required this.onPendingWhileDisconnected,
    required this.onBranchNameUpdated,
    required this.onUnauthorized,
    required this.onServerStatusChanged,
  })  : _api = api,
        _bluetooth = bluetooth,
        _printer = printer;

  void start() {
    _pollTimer?.cancel();
    _heartbeatTimer?.cancel();

    _pollTimer = Timer.periodic(
      Duration(seconds: AppConfig.pollIntervalSeconds),
      (_) => _poll(),
    );

    _heartbeatTimer = Timer.periodic(
      Duration(seconds: AppConfig.heartbeatIntervalSeconds),
      (_) => _heartbeat(),
    );

    // Run immediately on start
    _poll();
    _heartbeat();
  }

  void stop() {
    _pollTimer?.cancel();
    _heartbeatTimer?.cancel();
    _pollTimer = null;
    _heartbeatTimer = null;
  }

  Future<void> _poll() async {
    if (_processingJobs) return;

    List<PrintJob> jobs;
    try {
      jobs = await _api.fetchPendingJobs();
      onServerStatusChanged(true);
    } on UnauthorizedException {
      onUnauthorized();
      return;
    } on ApiException catch (e) {
      print('[POLL ERROR] ApiException: $e');
      onServerStatusChanged(false);
      return;
    } catch (e, st) {
      print('[POLL ERROR] Unexpected: $e\n$st');
      onServerStatusChanged(false);
      return;
    }

    if (jobs.isEmpty) {
      onPendingWhileDisconnected(0);
      return;
    }

    if (!_bluetooth.isConnected) {
      onPendingWhileDisconnected(jobs.length);
      return;
    }

    _processingJobs = true;
    try {
      for (final job in jobs) {
        await _processJob(job);
      }
    } finally {
      _processingJobs = false;
    }
  }

  Future<void> _processJob(PrintJob job) async {
    try {
      await _api.updateJobStatus(job.id, 'PRINTING');
      final bytes = _printer.generateReceipt(job.receiptData);
      for (int i = 0; i < job.copies; i++) {
        await _bluetooth.sendBytes(bytes);
      }
      final now = DateTime.now().toUtc().toIso8601String();
      await _api.updateJobStatus(job.id, 'COMPLETED', printedAt: now);
      onJobCompleted(PrintLogEntry(
        jobId: job.id,
        orderNumber: job.receiptData.orderNumber,
        timestamp: DateTime.now(),
        success: true,
      ));
    } catch (e) {
      final reason = e.toString();
      try {
        await _api.updateJobStatus(job.id, 'FAILED', failureReason: reason);
      } catch (_) {}
      onJobCompleted(PrintLogEntry(
        jobId: job.id,
        orderNumber: job.receiptData.orderNumber,
        timestamp: DateTime.now(),
        success: false,
        failureReason: reason,
      ));
    }
  }

  Future<void> _heartbeat() async {
    try {
      final result = await _api.sendHeartbeat();
      onBranchNameUpdated(result.branchName);
      onServerStatusChanged(true);
    } on UnauthorizedException {
      onUnauthorized();
    } on ApiException catch (e) {
      print('[HEARTBEAT ERROR] ApiException: $e');
      onServerStatusChanged(false);
    } catch (e, st) {
      print('[HEARTBEAT ERROR] Unexpected: $e\n$st');
      onServerStatusChanged(false);
    }
  }

  void dispose() {
    stop();
  }
}
