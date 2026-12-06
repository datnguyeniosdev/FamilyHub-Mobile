import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ports.dart';

class PrefsConfirmationOutbox implements ConfirmationOutbox {
  const PrefsConfirmationOutbox(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'confirm_outbox';

  @override
  Future<List<String>> all() async => _prefs.getStringList(_key) ?? const [];

  @override
  Future<void> add(String id) async {
    final list = {...await all(), id}.toList();
    await _prefs.setStringList(_key, list);
  }

  @override
  Future<void> remove(String id) async =>
      _prefs.setStringList(_key, (await all()).where((e) => e != id).toList());
}
