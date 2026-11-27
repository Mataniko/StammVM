import '../../models/app_settings.dart';
import '../services/binary_resolver_service.dart';
import '../services/config_ini_service.dart';

class SettingsRepository {
  AppSettings _settings;
  final bool _persistToNative;

  SettingsRepository({
    AppSettings? initialSettings,
    bool? persistToNative,
  })  : _persistToNative = persistToNative ?? (initialSettings == null),
        _settings = initialSettings ?? ConfigIniService.loadGlobalSettings() {
    if (_settings.binaryPath == null || _settings.binaryPath!.isEmpty) {
      final autoDetected = BinaryResolverService.findExecutable();
      if (autoDetected != null) {
        _settings = _settings.copyWith(executablePath: autoDetected);
      }
    }
  }

  AppSettings get settings => _settings;

  void updateSettings(AppSettings newSettings) {
    _settings = newSettings;
    if (_persistToNative) {
      ConfigIniService.saveGlobalSettings(newSettings);
    }
  }

  String? detectBinaryPath() {
    final detected = BinaryResolverService.findExecutable();
    if (detected != null) {
      _settings = _settings.copyWith(executablePath: detected);
    }
    return detected;
  }
}
