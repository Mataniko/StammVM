import 'dart:io';
import '../../models/game.dart';
import 'stammvm_ffi_service.dart';

/// Pure facade over ScummVM's C++ `EngineManager::detectGames` via [StammVMFfiService].
class GameScannerService {
  /// Scans [path] for compatible adventure games using C++ `stammvm_detect_games`.
  static Future<List<Game>> scanDirectory(
    String path, {
    String? customBinaryPath,
  }) async {
    final dir = Directory(path);
    if (!dir.existsSync()) return const [];

    if (StammVMFfiService.instance.isAvailable) {
      return StammVMFfiService.instance.detectGamesInDirectory(path);
    }
    return const [];
  }
}
