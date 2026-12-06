import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'panic_button_service.dart';

/// Adapter over flutter_blue_plus (CoreBluetooth on iOS, android.bluetooth.le on Android).
/// Service/characteristic UUIDs are placeholders until the hardware spec is approved (open decision).
class BlePanicButtonService implements PanicButtonService {
  BlePanicButtonService({Guid? service, Guid? characteristic})
    : _service = service ?? Guid('0000f001-0000-1000-8000-00805f9b34fb'),
      _characteristic =
          characteristic ?? Guid('0000f002-0000-1000-8000-00805f9b34fb');

  final Guid _service;
  final Guid _characteristic;
  final _presses = StreamController<PanicPress>.broadcast();
  final _subs = <String, StreamSubscription<List<int>>>{};

  @override
  Stream<PanicAdapterState> get state => FlutterBluePlus.adapterState.map(
    (s) => switch (s) {
      BluetoothAdapterState.on => PanicAdapterState.ready,
      BluetoothAdapterState.off => PanicAdapterState.off,
      BluetoothAdapterState.unauthorized => PanicAdapterState.unauthorized,
      BluetoothAdapterState.unavailable => PanicAdapterState.unsupported,
      _ => PanicAdapterState.off,
    },
  );

  @override
  Stream<PanicPress> get presses => _presses.stream;

  @override
  Future<List<String>> scan({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await FlutterBluePlus.startScan(withServices: [_service], timeout: timeout);
    await FlutterBluePlus.isScanning.where((v) => !v).first;
    return FlutterBluePlus.lastScanResults
        .map((r) => r.device.remoteId.str)
        .toList();
  }

  @override
  Future<void> pair(String deviceId) async {
    final d = BluetoothDevice.fromId(deviceId);
    await d.connect(autoConnect: true, mtu: null);
    for (final s in await d.discoverServices()) {
      if (s.uuid != _service) continue;
      for (final c in s.characteristics.where(
        (c) => c.uuid == _characteristic,
      )) {
        await c.setNotifyValue(true);
        _subs[deviceId] = c.onValueReceived.listen(
          (_) => _presses.add(PanicPress(deviceId, DateTime.now())),
        );
      }
    }
  }

  @override
  Future<void> unpair(String deviceId) async {
    await _subs.remove(deviceId)?.cancel();
    await BluetoothDevice.fromId(deviceId).disconnect();
  }
}
