import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;

import '../../../shared/tr.dart';

class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone});
  final String name;
  final String phone;
  Map<String, String> toJson() => {'name': name, 'phone': phone};
  factory EmergencyContact.fromJson(Map<String, dynamic> j) =>
      EmergencyContact(name: j['name'] as String, phone: j['phone'] as String);
}

/// Per-device settings. Persisted; applied app-wide (text size, motion) or by the features that read them.
class AppSettings {
  const AppSettings({
    this.phone = '',
    this.textScale = 1.0,
    this.haptics = true,
    this.reduceMotion = false,
    this.hideLockScreenContent = true,
    this.shareReadReceipts = true,
    this.contacts = defaultContacts,
    this.lang = AppLang.vi,
    this.appearance = ThemeMode.system,
  });
  final String phone;
  final double textScale;
  final bool haptics;
  final bool reduceMotion;

  /// Spec N01/N02: details of a notification are hidden on the lock screen unless the user opts out.
  final bool hideLockScreenContent;
  final bool shareReadReceipts;

  /// First contact is the primary one: Home call buttons dial it.
  final List<EmergencyContact> contacts;

  /// UI language (spec: Vietnamese and English first).
  final AppLang lang;

  /// Light, dark, or follow the device. Dark uses its own tokens (spec section 7).
  final ThemeMode appearance;

  static const defaultContacts = [
    EmergencyContact(name: 'Hà', phone: '0901234569'),
    EmergencyContact(name: 'Minh', phone: '0901234580'),
  ];
  static const textScales = [1.0, 1.15, 1.3, 1.5];
  static const maxContacts = 5;

  EmergencyContact? get primary => contacts.isEmpty ? null : contacts.first;

  AppSettings copyWith({
    String? phone,
    double? textScale,
    bool? haptics,
    bool? reduceMotion,
    bool? hideLockScreenContent,
    bool? shareReadReceipts,
    List<EmergencyContact>? contacts,
    AppLang? lang,
    ThemeMode? appearance,
  }) => AppSettings(
    phone: phone ?? this.phone,
    textScale: textScale ?? this.textScale,
    haptics: haptics ?? this.haptics,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    hideLockScreenContent: hideLockScreenContent ?? this.hideLockScreenContent,
    shareReadReceipts: shareReadReceipts ?? this.shareReadReceipts,
    contacts: contacts ?? this.contacts,
    lang: lang ?? this.lang,
    appearance: appearance ?? this.appearance,
  );

  String encodeContacts() => jsonEncode([for (final c in contacts) c.toJson()]);
  static List<EmergencyContact> decodeContacts(String? s) {
    if (s == null) return defaultContacts;
    try {
      return [
        for (final j in jsonDecode(s) as List)
          EmergencyContact.fromJson(j as Map<String, dynamic>),
      ];
    } on Object {
      return defaultContacts;
    }
  }
}
