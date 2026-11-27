import 'package:flutter/foundation.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/game_scanner_service.dart';
import '../models/game.dart';

class ScannerViewModel extends ChangeNotifier {
  final GameRepository _gameRepository;
  final SettingsRepository _settingsRepository;

  String _targetPath = '';
  bool _isScanning = false;
  String _statusMessage = '';
  final List<Game> _discoveredCandidates = [];
  final Set<String> _selectedGameIds = {};

  ScannerViewModel({
    required GameRepository gameRepository,
    required SettingsRepository settingsRepository,
  })  : _gameRepository = gameRepository,
        _settingsRepository = settingsRepository;

  String get targetPath => _targetPath;
  bool get isScanning => _isScanning;
  String get statusMessage => _statusMessage;
  List<Game> get discoveredCandidates => List.unmodifiable(_discoveredCandidates);
  Set<String> get selectedGameIds => Set.unmodifiable(_selectedGameIds);

  void setTargetPath(String path) {
    if (_targetPath == path) return;
    _targetPath = path;
    notifyListeners();
  }

  Future<void> startScan() async {
    final path = _targetPath.trim();
    if (path.isEmpty) return;

    _isScanning = true;
    _discoveredCandidates.clear();
    _selectedGameIds.clear();
    _statusMessage = 'Scanning $path...';
    notifyListeners();

    final candidates = await GameScannerService.scanDirectory(
      path,
      customBinaryPath: _settingsRepository.settings.binaryPath,
    );

    _isScanning = false;
    _discoveredCandidates.addAll(candidates);
    _selectedGameIds.addAll(candidates.map((g) => g.id));
    _statusMessage = candidates.isEmpty
        ? 'No recognized adventure game directories found in "$path".'
        : 'Discovered ${_discoveredCandidates.length} compatible game(s).';
    notifyListeners();
  }

  void toggleCandidate(String gameId) {
    if (_selectedGameIds.contains(gameId)) {
      _selectedGameIds.remove(gameId);
    } else {
      _selectedGameIds.add(gameId);
    }
    notifyListeners();
  }

  void toggleSelectAll() {
    if (_selectedGameIds.length == _discoveredCandidates.length) {
      _selectedGameIds.clear();
    } else {
      _selectedGameIds.clear();
      _selectedGameIds.addAll(_discoveredCandidates.map((g) => g.id));
    }
    notifyListeners();
  }

  List<Game> importSelected({bool persistToRepository = true}) {
    final selected = _discoveredCandidates
        .where((g) => _selectedGameIds.contains(g.id))
        .toList();
    if (selected.isNotEmpty && persistToRepository) {
      return _gameRepository.addGames(selected);
    }
    return selected;
  }
}

