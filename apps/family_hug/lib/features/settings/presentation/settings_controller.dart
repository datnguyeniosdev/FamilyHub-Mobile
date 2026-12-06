import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/tr.dart';
import '../domain/settings.dart';

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final p = ref.read(sharedPreferencesProvider);
    return AppSettings(
      phone: p.getString('fh.phone') ?? '',
      textScale: p.getDouble('fh.textScale') ?? 1.0,
      haptics: p.getBool('fh.haptics') ?? true,
      reduceMotion: p.getBool('fh.reduceMotion') ?? false,
      hideLockScreenContent: p.getBool('fh.hideLock') ?? true,
      shareReadReceipts: p.getBool('fh.receipts') ?? true,
      contacts: AppSettings.decodeContacts(p.getString('fh.contacts')),
      lang: AppLang.values.asNameMap()[p.getString('fh.lang')] ?? AppLang.vi,
      appearance:
          ThemeMode.values.asNameMap()[p.getString('fh.appearance')] ??
          ThemeMode.system,
    );
  }

  void _set(AppSettings s) {
    state = s;
    ref.read(sharedPreferencesProvider)
      ..setString('fh.phone', s.phone)
      ..setDouble('fh.textScale', s.textScale)
      ..setBool('fh.haptics', s.haptics)
      ..setBool('fh.reduceMotion', s.reduceMotion)
      ..setBool('fh.hideLock', s.hideLockScreenContent)
      ..setBool('fh.receipts', s.shareReadReceipts)
      ..setString('fh.contacts', s.encodeContacts())
      ..setString('fh.lang', s.lang.name)
      ..setString('fh.appearance', s.appearance.name);
  }

  void setPhone(String v) => _set(state.copyWith(phone: v));
  void setTextScale(double v) => _set(state.copyWith(textScale: v));
  void setHaptics(bool v) => _set(state.copyWith(haptics: v));
  void setAppearance(ThemeMode m) => _set(state.copyWith(appearance: m));
  void setLang(AppLang l) => _set(state.copyWith(lang: l));
  void setReduceMotion(bool v) => _set(state.copyWith(reduceMotion: v));
  void setHideLock(bool v) => _set(state.copyWith(hideLockScreenContent: v));
  void setReceipts(bool v) => _set(state.copyWith(shareReadReceipts: v));

  /// Returns an error text or null. Contacts are capped and de-duplicated by phone.
  String? addContact(EmergencyContact c) {
    if (state.contacts.length >= AppSettings.maxContacts) {
      return 'Tối đa ${AppSettings.maxContacts} liên hệ khẩn cấp.';
    }
    if (state.contacts.any((x) => x.phone == c.phone)) {
      return 'Số này đã có trong danh sách.';
    }
    _set(state.copyWith(contacts: [...state.contacts, c]));
    return null;
  }

  void removeContact(EmergencyContact c) => _set(
    state.copyWith(
      contacts: [
        for (final x in state.contacts)
          if (x.phone != c.phone) x,
      ],
    ),
  );
  void insertContact(int index, EmergencyContact c) {
    final l = [...state.contacts]
      ..insert(index.clamp(0, state.contacts.length), c);
    _set(state.copyWith(contacts: l));
  }

  /// One tap: this contact becomes the primary one that Home buttons dial.
  void makePrimary(EmergencyContact c) => _set(
    state.copyWith(
      contacts: [
        c,
        for (final x in state.contacts)
          if (x.phone != c.phone) x,
      ],
    ),
  );

  /// Success feedback for one-tap actions, only if the user wants it.
  void tapFeedback() {
    if (!state.haptics) return;
    // Best-effort: haptics must never be able to break a one-tap action.
    HapticFeedback.mediumImpact().ignore();
  }

  void reset() => _set(const AppSettings());
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
