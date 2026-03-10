import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../config/app_config.dart';

enum BluetoothConnectionState { disconnected, connecting, connected, reconnecting }

class BluetoothService {
  BluetoothConnection? _connection;
  BluetoothConnectionState _state = BluetoothConnectionState.disconnected;
  int _reconnectAttempts = 0;
  String? _connectedMac;
  Timer? _reconnectTimer;

  final StreamController<BluetoothConnectionState> _stateController =
      StreamController<BluetoothConnectionState>.broadcast();

  Stream<BluetoothConnectionState> get stateStream => _stateController.stream;
  BluetoothConnectionState get state => _state;
  bool get isConnected => _state == BluetoothConnectionState.connected;

  void _setState(BluetoothConnectionState s) {
    _state = s;
    _stateController.add(s);
  }

  void setPreferredDevice(String? macAddress) {
    _connectedMac = macAddress;
  }

  Future<bool> isBluetoothEnabled() async {
    final state = await FlutterBluetoothSerial.instance.state;
    return state == BluetoothState.STATE_ON;
  }

  Future<List<BluetoothDevice>> getBondedDevices() async {
    return FlutterBluetoothSerial.instance.getBondedDevices();
  }

  Future<List<BluetoothDevice>> discoverDevices({
    void Function(BluetoothDevice)? onDeviceFound,
  }) async {
    final devices = <BluetoothDevice>[];
    final completer = Completer<List<BluetoothDevice>>();

    final subscription = FlutterBluetoothSerial.instance
        .startDiscovery()
        .listen((result) {
      if (!devices.any((d) => d.address == result.device.address)) {
        devices.add(result.device);
        onDeviceFound?.call(result.device);
      }
    });

    Timer(
      Duration(seconds: AppConfig.scanTimeoutSeconds),
      () {
        subscription.cancel();
        FlutterBluetoothSerial.instance.cancelDiscovery();
        if (!completer.isCompleted) completer.complete(devices);
      },
    );

    return completer.future;
  }

  Future<void> connect(String macAddress, {bool resetAttempts = true}) async {
    _setState(BluetoothConnectionState.connecting);
    _connectedMac = macAddress;
    if (resetAttempts) _reconnectAttempts = 0;

    try {
      _connection = await BluetoothConnection.toAddress(macAddress);
      _setState(BluetoothConnectionState.connected);
      _reconnectAttempts = 0;
      _listenForDisconnect();
    } catch (e) {
      _setState(BluetoothConnectionState.disconnected);
      rethrow;
    }
  }

  void _listenForDisconnect() {
    _connection?.input?.listen(
      (_) {},
      onDone: _onDisconnected,
      onError: (_) => _onDisconnected(),
      cancelOnError: true,
    );
  }

  void _onDisconnected() {
    _connection = null;
    _setState(BluetoothConnectionState.disconnected);
    _startReconnect();
  }

  void _startReconnect() {
    if (_connectedMac == null) return;
    if (_reconnectAttempts >= AppConfig.maxReconnectAttempts) return;

    _setState(BluetoothConnectionState.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(
      Duration(seconds: AppConfig.reconnectIntervalSeconds),
      () async {
        _reconnectAttempts++;
        try {
          await connect(_connectedMac!, resetAttempts: false);
        } catch (_) {
          if (_reconnectAttempts < AppConfig.maxReconnectAttempts) {
            _startReconnect();
          } else {
            _setState(BluetoothConnectionState.disconnected);
          }
        }
      },
    );
  }

  Future<void> reconnectManually() async {
    if (_connectedMac == null) return;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    await connect(_connectedMac!);
  }

  Future<void> sendBytes(Uint8List bytes) async {
    if (_connection == null || !isConnected) {
      throw Exception('Printer not connected');
    }
    _connection!.output.add(bytes);
    await _connection!.output.allSent;
  }

  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    _connectedMac = null;
    _reconnectAttempts = 0;
    await _connection?.close();
    _connection = null;
    _setState(BluetoothConnectionState.disconnected);
  }

  void dispose() {
    _reconnectTimer?.cancel();
    _stateController.close();
    _connection?.close();
  }
}
