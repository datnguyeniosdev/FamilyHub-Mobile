enum PanicAdapterState { unsupported, off, unauthorized, ready }

/// A press on a paired physical SOS / check-in button (BLE peripheral).
class PanicPress {
  const PanicPress(this.deviceId, this.at);
  final String deviceId;
  final DateTime at;
}

/// Port. Use cases: wearable SOS button, bedside check-in button. Optional feature, off by default.
abstract interface class PanicButtonService {
  Stream<PanicAdapterState> get state;
  Stream<PanicPress> get presses;

  /// Scan for peripherals that expose the Family Hug button service.
  Future<List<String>> scan({Duration timeout = const Duration(seconds: 8)});
  Future<void> pair(String deviceId);
  Future<void> unpair(String deviceId);
}
