import 'dart:convert';
import 'dart:io';
import '../../domain/models/launch_result.dart';
import '../../models/app_settings.dart';
import '../../models/game.dart';
import 'binary_resolver_service.dart';

class ProcessLauncherService {
  /// Launches a [Game] via the StammVM engine binary with flags derived from [settings].
  static Future<LaunchResult> launchGame(
      Game game, AppSettings settings) async {
    final exe =
        BinaryResolverService.findExecutable(customPath: settings.binaryPath);
    if (exe == null) {
      final cmdFallback = 'StammVM -p "${game.path}" ${game.id}';
      return LaunchResult(
        success: false,
        message:
            'Could not find StammVM binary. Compile StammVM.exe first or configure binary path in Settings.',
        commandLine: cmdFallback,
      );
    }

    final args =
        settings.buildCommandLineArgs(gameId: game.id, gamePath: game.path);
    final commandDisplay =
        '$exe ${args.map((a) => a.contains(' ') ? '"$a"' : a).join(' ')}';

    try {
      final process = await Process.start(
        exe,
        args,
        mode: ProcessStartMode.detached,
        workingDirectory:
            game.path.isNotEmpty && Directory(game.path).existsSync()
                ? game.path
                : null,
      );

      return LaunchResult(
        success: true,
        message: 'Engine spawned successfully (PID: ${process.pid})',
        pid: process.pid,
        commandLine: commandDisplay,
      );
    } catch (e) {
      return LaunchResult(
        success: false,
        message: 'Failed to spawn process: $e',
        commandLine: commandDisplay,
      );
    }
  }

  /// Terminates a running game process by its PID.
  static bool stopProcess(int pid) {
    try {
      return Process.killPid(pid);
    } catch (_) {
      return false;
    }
  }

  /// Lists configured targets from StammVM via CLI JSON output.
  static List<Game> listConfiguredTargets(String exe) {
    try {
      final processResult = Process.runSync(exe, ['--list-targets-json']);
      if (processResult.exitCode == 0 &&
          (processResult.stdout as String).isNotEmpty) {
        final decoded = jsonDecode(processResult.stdout as String);
        if (decoded is List) {
          return decoded.map((item) {
            return Game(
              id: item['id'] as String? ?? 'unknown',
              engineId: item['engineId'] as String? ?? '',
              title: item['title'] as String? ?? 'Untitled',
              path: item['path'] as String? ?? '',
              platform: item['platform'] as String? ?? 'DOS',
              releaseYear: item['releaseYear'] as String?,
              developer: item['developer'] as String?,
              isFavorite: item['isFavorite'] as bool? ?? false,
              isValid: true,
            );
          }).toList();
        }
      }
    } catch (_) {}
    return [];
  }
}
