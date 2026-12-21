import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database.dart';

abstract interface class LocalStore {
  Future<String?> readToken();
  Future<void> saveToken(String? token);
  Future<List<String>> recent(String user);
  Future<void> remember(String user, String query);
  Future<String?> lastType();
  Future<void> saveType(String type);
  Future<void> close();
}

class DeviceStore implements LocalStore {
  DeviceStore(this.scope);
  final String scope;
  final _prefs = SharedPreferencesAsync();
  final _vault = const FlutterSecureStorage();
  AppDatabase? _db;
  AppDatabase get db =>
      _db ??= AppDatabase(driftDatabase(name: 'voice_search'));
  String get _key => 'session.$scope';
  @override
  Future<String?> readToken() => _vault.read(key: _key);
  @override
  Future<void> saveToken(String? token) => token == null
      ? _vault.delete(key: _key)
      : _vault.write(key: _key, value: token);
  @override
  Future<String?> lastType() => _prefs.getString('match.type.$scope');
  @override
  Future<void> saveType(String type) =>
      _prefs.setString('match.type.$scope', type);
  @override
  Future<List<String>> recent(String user) async => kIsWeb
      ? (await _prefs.getStringList('history.$scope.$user') ?? [])
      : db.recent('$scope.$user');
  @override
  Future<void> remember(String user, String query) async {
    if (kIsWeb) {
      await _prefs.setStringList(
        'history.$scope.$user',
        {query, ...await recent(user)}.take(8).toList(),
      );
    } else {
      await db.remember('$scope.$user', query);
    }
  }

  @override
  Future<void> close() async {
    await _db?.close();
  }
}
