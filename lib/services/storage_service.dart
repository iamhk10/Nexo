import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/network_utils.dart';
import '../models/transfer_task.dart';

/// Settings and transfer history, stored only on this device.
class StorageService {
  Box<dynamic>? _settings;
  Box<dynamic>? _history;
  final Map<String, dynamic> _memory = {};
  final List<HistoryEntry> _memoryHistory = [];

  static const int _maxHistory = 500;

  /// Without [open] everything stays in memory (used by tests).
  Future<void> open() async {
    Hive.init((await getApplicationSupportDirectory()).path);
    _settings = await Hive.openBox<dynamic>('settings');
    _history = await Hive.openBox<dynamic>('history');
  }

  T? _get<T>(String key) =>
      (_settings == null ? _memory[key] : _settings!.get(key)) as T?;

  Future<void> _put(String key, Object value) async {
    if (_settings == null) {
      _memory[key] = value;
    } else {
      await _settings!.put(key, value);
    }
  }

  String get deviceId {
    var id = _get<String>('deviceId');
    if (id == null) {
      id = randomId(12);
      _put('deviceId', id);
    }
    return id;
  }

  String? get deviceName => _get<String>('deviceName');
  Future<void> setDeviceName(String name) => _put('deviceName', name);

  int? get avatar => _get<int>('avatar');
  Future<void> setAvatar(int index) => _put('avatar', index);

  bool get onboarded => _get<bool>('onboarded') ?? false;
  Future<void> setOnboarded() => _put('onboarded', true);

  String get themeMode => _get<String>('themeMode') ?? 'light';
  Future<void> setThemeMode(String mode) => _put('themeMode', mode);

  /// Newest first.
  List<HistoryEntry> get history {
    if (_history == null) return _memoryHistory.reversed.toList();
    return [
      for (final value in _history!.values.toList().reversed)
        HistoryEntry.fromMap(value as Map),
    ];
  }

  Future<void> addHistory(List<HistoryEntry> entries) async {
    final box = _history;
    if (box == null) {
      _memoryHistory.addAll(entries);
      return;
    }
    await box.addAll([for (final e in entries) e.toMap()]);
    if (box.length > _maxHistory) {
      await box.deleteAll(box.keys.take(box.length - _maxHistory).toList());
    }
  }

  Future<void> clearHistory() async {
    _memoryHistory.clear();
    await _history?.clear();
  }
}
