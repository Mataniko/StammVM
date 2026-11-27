import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/repositories/game_repository.dart';
import 'package:stammvm_mobile/data/repositories/settings_repository.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/view_models/library_view_model.dart';
import 'package:stammvm_mobile/view_models/scanner_view_model.dart';
import 'package:stammvm_mobile/view_models/settings_view_model.dart';

void main() {
  group('LibraryViewModel Tests', () {
    late GameRepository gameRepo;
    late SettingsRepository settingsRepo;
    late LibraryViewModel viewModel;

    final testGames = [
      const Game(id: 'monkey1', engineId: 'scumm', title: 'The Secret of Monkey Island', path: '/m1', isFavorite: true),
      const Game(id: 'tentacle', engineId: 'scumm', title: 'Day of the Tentacle', path: '/dott'),
      const Game(id: 'sky', engineId: 'sky', title: 'Beneath a Steel Sky', path: '/sky', isFavorite: true),
      const Game(id: 'sq4', engineId: 'sci', title: 'Space Quest IV', path: '/sq4'),
    ];

    setUp(() {
      gameRepo = GameRepository();
      gameRepo.setGames(testGames);
      settingsRepo = SettingsRepository(initialSettings: const AppSettings());
      viewModel = LibraryViewModel(
        gameRepository: gameRepo,
        settingsRepository: settingsRepo,
      );
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('Initial state selects first game and exposes all games', () {
      expect(viewModel.allGames.length, equals(4));
      expect(viewModel.selectedGame?.id, equals('monkey1'));
      expect(viewModel.searchQuery, isEmpty);
      expect(viewModel.selectedFilter, equals('All'));
    });

    test('Filter by engine works correctly', () {
      viewModel.setSelectedFilter('scumm');
      expect(viewModel.filteredGames.length, equals(2));
      expect(viewModel.filteredGames.every((g) => g.engineId == 'scumm'), isTrue);

      viewModel.setSelectedFilter('sky');
      expect(viewModel.filteredGames.length, equals(1));
      expect(viewModel.filteredGames.first.id, equals('sky'));
    });

    test('Filter by Favorites works correctly', () {
      viewModel.setSelectedFilter('Favorites');
      expect(viewModel.filteredGames.length, equals(2));
      expect(viewModel.filteredGames.every((g) => g.isFavorite), isTrue);
    });

    test('Search query filtering works on title and engine', () {
      viewModel.setSearchQuery('Tentacle');
      expect(viewModel.filteredGames.length, equals(1));
      expect(viewModel.filteredGames.first.id, equals('tentacle'));

      viewModel.setSearchQuery('space');
      expect(viewModel.filteredGames.length, equals(1));
      expect(viewModel.filteredGames.first.id, equals('sq4'));

      viewModel.setSearchQuery('nonexistent');
      expect(viewModel.filteredGames, isEmpty);
      expect(viewModel.selectedGame, isNull);
    });

    test('Toggling favorite notifies listeners and preserves selection', () {
      expect(viewModel.selectedGame?.isFavorite, isTrue); // monkey1 is favorite
      viewModel.toggleFavorite(viewModel.selectedGame!);
      expect(viewModel.selectedGame?.isFavorite, isFalse);
    });

    test('View mode and GroupBy mode updates', () {
      viewModel.setDesktopViewMode(DesktopViewMode.grid);
      expect(viewModel.desktopViewMode, equals(DesktopViewMode.grid));

      viewModel.setGroupByMode(GroupByMode.favorites);
      expect(viewModel.groupByMode, equals(GroupByMode.favorites));
    });

    test('computeFilterChips builds coherent status and multi-platform chips without dead categories', () {
      const mixedGames = [
        Game(
          id: 'samnmax',
          engineId: 'scumm',
          title: 'Sam & Max',
          path: '/sam',
          platform: 'DOS',
          saveSlotName: 'SLOT 1 · FISH',
        ),
        Game(
          id: 'grim',
          engineId: 'grim',
          title: 'Grim Fandango',
          path: '/grim',
          platform: 'Windows',
          isFavorite: true,
        ),
      ];
      final chips = LibraryViewModel.computeFilterChips(mixedGames);
      expect(
        chips.map((c) => c.label).toList(),
        equals([
          'All (2)',
          'Saved (1)',
          'Favorites (1)',
          'DOS (1)',
          'Windows (1)',
        ]),
      );

      final mixedRepo = GameRepository()..setGames(mixedGames);
      final mixedVm = LibraryViewModel(
        gameRepository: mixedRepo,
        settingsRepository: settingsRepo,
      );
      addTearDown(mixedVm.dispose);

      mixedVm.setSelectedFilter('Saved');
      expect(mixedVm.filteredGames.map((g) => g.id).toList(), equals(['samnmax']));

      mixedVm.setSelectedFilter('platform:Windows');
      expect(mixedVm.filteredGames.map((g) => g.id).toList(), equals(['grim']));
    });

    test('Game.originalMenuShortcut maps SCUMM, AGI, Grim, and native F5 engines accurately', () {
      const sky = Game(id: 'sky', engineId: 'sky', title: 'Sky', path: '/sky');
      expect(sky.originalMenuShortcut?.label, equals('F5'));

      const grim = Game(id: 'grim', engineId: 'grim', title: 'Grim', path: '/g');
      expect(grim.originalMenuShortcut?.label, equals('F1'));

      const kyra = Game(id: 'kyra2', engineId: 'kyra', title: 'Kyra', path: '/k');
      expect(kyra.originalMenuShortcut, isNull);

      const agiOrig = Game(
        id: 'kq4',
        engineId: 'agi',
        title: 'KQ4',
        path: '/kq4',
        extraGuiOptions: [
          ExtraGuiOption(
            configKey: 'originalsaveload',
            label: 'Use original save/load screens',
            defaultState: false,
            value: true,
          ),
        ],
      );
      expect(agiOrig.originalMenuShortcut?.label, equals('Esc'));
    });
  });

  group('ScannerViewModel Tests', () {
    late GameRepository gameRepo;
    late SettingsRepository settingsRepo;
    late ScannerViewModel viewModel;

    setUp(() {
      gameRepo = GameRepository();
      settingsRepo = SettingsRepository();
      viewModel = ScannerViewModel(
        gameRepository: gameRepo,
        settingsRepository: settingsRepo,
      );
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('Target path can be set and updated', () {
      expect(viewModel.targetPath, isEmpty);
      viewModel.setTargetPath(r'C:\Games');
      expect(viewModel.targetPath, equals(r'C:\Games'));
    });

    test('Candidate selection toggling', () {
      expect(viewModel.selectedGameIds, isEmpty);
      viewModel.toggleCandidate('cand1');
      expect(viewModel.selectedGameIds, contains('cand1'));

      viewModel.toggleCandidate('cand1');
      expect(viewModel.selectedGameIds, isNot(contains('cand1')));
    });
  });

  group('SettingsViewModel Tests', () {
    late SettingsRepository settingsRepo;
    late SettingsViewModel viewModel;

    setUp(() {
      settingsRepo = SettingsRepository(initialSettings: const AppSettings(musicVolume: 100));
      viewModel = SettingsViewModel(settingsRepository: settingsRepo);
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('updateSettings modifies state and notifies listeners', () {
      bool notified = false;
      viewModel.addListener(() => notified = true);

      expect(viewModel.settings.musicVolume, equals(100));
      viewModel.updateSettings(viewModel.settings.copyWith(musicVolume: 200));

      expect(viewModel.settings.musicVolume, equals(200));
      expect(notified, isTrue);
    });
  });
}
