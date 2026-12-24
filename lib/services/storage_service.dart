import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../l10n/app_strings.dart';
import '../models/bottle.dart';
import '../models/favorite_bottle.dart';
import '../models/pairing_result.dart';

enum AppThemeMode {
  system('Sistema'),
  light('Chiaro'),
  dark('Scuro');

  final String label;
  const AppThemeMode(this.label);
}

class AppSettings {
  final AppThemeMode themeMode;
  final AppLanguage language;
  final String apiKey; // override salvato (può essere vuoto)
  final String territory;
  final String modelId; // preset selezionato
  final String customModelId;

  const AppSettings({
    this.apiKey = '',
    this.territory = AppConstants.defaultTerritory,
    this.modelId = AppConstants.defaultModelId,
    this.customModelId = '',
    this.themeMode = AppThemeMode.system,
    this.language = AppLanguage.it,
  });

  String get effectiveApiKey =>
      apiKey.trim().isNotEmpty ? apiKey.trim() : AppConstants.geminiApiKeyFromEnv;
  bool get hasApiKey => effectiveApiKey.isNotEmpty;
  String get effectiveModelId =>
      customModelId.trim().isNotEmpty ? customModelId.trim() : modelId;

  AppSettings copyWith(
          {String? apiKey,
          String? territory,
          String? modelId,
          String? customModelId,
          AppThemeMode? themeMode,
          AppLanguage? language}) =>
      AppSettings(
        apiKey: apiKey ?? this.apiKey,
        territory: territory ?? this.territory,
        modelId: modelId ?? this.modelId,
        customModelId: customModelId ?? this.customModelId,
        themeMode: themeMode ?? this.themeMode,
        language: language ?? this.language,
      );

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'territory': territory,
        'modelId': modelId,
        'customModelId': customModelId,
        'themeMode': themeMode.name,
        'language': language.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        apiKey: (j['apiKey'] ?? '').toString(),
        territory: (j['territory'] ?? AppConstants.defaultTerritory).toString(),
        // I preset di versioni precedenti (es. 2.5) passano al nuovo default.
        modelId: AppConstants.modelPresets.any((m) => m.id == j['modelId'])
            ? j['modelId'] as String
            : AppConstants.defaultModelId,
        customModelId: (j['customModelId'] ?? '').toString(),
        themeMode: AppThemeMode.values
                .where((m) => m.name == j['themeMode'])
                .firstOrNull ??
            AppThemeMode.system,
        language: AppLanguage.parse(j['language']),
      );
}

class StorageService {
  static const _kCellar = 'cellar_v1';
  static const _kHistory = 'history_v1';
  static const _kSettings = 'settings_v1';
  static const _kFavorites = 'favorites_v1';

  final SharedPreferences _prefs;
  StorageService(this._prefs);

  static Future<StorageService> create() async =>
      StorageService(await SharedPreferences.getInstance());

  List<Bottle> loadCellar() => Bottle.decodeList(_prefs.getString(_kCellar));
  Future<void> saveCellar(List<Bottle> l) =>
      _prefs.setString(_kCellar, Bottle.encodeList(l));

  List<SavedPairing> loadHistory() =>
      SavedPairing.decodeList(_prefs.getString(_kHistory));
  Future<void> saveHistory(List<SavedPairing> l) =>
      _prefs.setString(_kHistory, SavedPairing.encodeList(l));

  List<FavoriteBottle> loadFavorites() =>
      FavoriteBottle.decodeList(_prefs.getString(_kFavorites));
  Future<void> saveFavorites(List<FavoriteBottle> l) =>
      _prefs.setString(_kFavorites, FavoriteBottle.encodeList(l));

  AppSettings loadSettings() {
    final raw = _prefs.getString(_kSettings);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings s) =>
      _prefs.setString(_kSettings, jsonEncode(s.toJson()));
}
