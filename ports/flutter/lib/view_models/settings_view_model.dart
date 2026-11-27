import 'package:flutter/foundation.dart';
import '../data/repositories/settings_repository.dart';
import '../models/app_settings.dart';

class SettingsViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepository;

  SettingsViewModel({
    required SettingsRepository settingsRepository,
  }) : _settingsRepository = settingsRepository;

  AppSettings get settings => _settingsRepository.settings;

  void updateSettings(AppSettings newSettings) {
    _settingsRepository.updateSettings(newSettings);
    notifyListeners();
  }

  String? detectBinaryPath() {
    final detected = _settingsRepository.detectBinaryPath();
    notifyListeners();
    return detected;
  }
}

