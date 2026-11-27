import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint;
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
    final exists = dir.existsSync();
    final ffiReady = StammVMFfiService.instance.isAvailable;
    debugPrint('[GameScannerService] scanDirectory("$path") exists=$exists ffiReady=$ffiReady');
    if (!exists) return const [];

    if (ffiReady) {
      final games = StammVMFfiService.instance.detectGamesInDirectory(path);
      debugPrint('[GameScannerService] detectGamesInDirectory -> ${games.length} game(s)');
      return games;
    }
    return const [];
  }
}
