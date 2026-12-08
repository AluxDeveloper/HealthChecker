import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/settings.dart';
import 'haptics.dart';

/// Ține setările și le salvează pe dispozitiv.
class SettingsStore extends ChangeNotifier {
  SettingsStore([AppSettings initial = const AppSettings()])
    : _value = initial {
    Haptics.enabled = initial.haptics;
  }

  static const _key = 'settings_v1';
  AppSettings _value;

  AppSettings get value => _value;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      _value = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      Haptics.enabled = _value.haptics;
      notifyListeners();
    } catch (_) {
      // Setări corupte: rămân cele implicite.
    }
  }

  Future<void> update(AppSettings Function(AppSettings s) change) async {
    _value = change(_value);
    Haptics.enabled = _value.haptics;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_value.toJson()));
  }
}
