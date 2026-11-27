import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/data/services/stammvm_ffi_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/views/desktop/widgets/printed_spec_sticker.dart';
import 'package:stammvm_mobile/views/ingame_viewport_view.dart';

void main() {
  group('FfiKeymapperTranslator Function Key & Hotkey Mapping', () {
    test('Bare F1..F12 emit ScummVM ASCII_F1..ASCII_F12 (315..326)', () {
      final f1 = FfiKeymapperTranslator.mapLogicalKey(LogicalKeyboardKey.f1);
      final f5 = FfiKeymapperTranslator.mapLogicalKey(LogicalKeyboardKey.f5);
      final f8 = FfiKeymapperTranslator.mapLogicalKey(LogicalKeyboardKey.f8);
      final f12 = FfiKeymapperTranslator.mapLogicalKey(LogicalKeyboardKey.f12);

      expect(f1, equals((keycode: 282, ascii: 315)));
      expect(f5, equals((keycode: 286, ascii: 319)));
      expect(f8, equals((keycode: 289, ascii: 322)));
      expect(f12, equals((keycode: 293, ascii: 326)));
    });

    test('Ctrl+F5 and Alt+F5 suppress function-key ASCII so Global/Engine chord works cleanly', () {
      final ctrlF5 = FfiKeymapperTranslator.mapLogicalKey(
        LogicalKeyboardKey.f5,
        modifiers: FfiKeymapperTranslator.modCtrl,
      );
      final altF5 = FfiKeymapperTranslator.mapLogicalKey(
        LogicalKeyboardKey.f5,
        modifiers: FfiKeymapperTranslator.modAlt,
      );
      final shiftF5 = FfiKeymapperTranslator.mapLogicalKey(
        LogicalKeyboardKey.f5,
        modifiers: FfiKeymapperTranslator.modShift,
      );

      expect(ctrlF5, equals((keycode: 286, ascii: 0)));
      expect(altF5, equals((keycode: 286, ascii: 0)));
      expect(shiftF5, equals((keycode: 286, ascii: 319)));
    });
  });

  group('C++ MetaEngine ExtraGuiOptions FFI Facade', () {
    late Directory tempDir;
    late String tempIniPath;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('stammvm_extra_opts_test_');
      tempIniPath = '${tempDir.path}${Platform.pathSeparator}test_stammvm.ini';
      File(tempIniPath).writeAsStringSync(
        '[scummvm]\n'
        'subtitles=true\n\n'
        '[samnmax]\n'
        'engineid=scumm\n'
        'gameid=samnmax\n'
        'description=Sam & Max Hit the Road (CD/DOS/English)\n'
        'platform=pc\n'
        'language=en\n'
        'guioptions=gameOption4 gameOption6\n\n'
        '[sky]\n'
        'engineid=sky\n'
        'gameid=sky\n'
        'description=Beneath a Steel Sky\n'
        'platform=pc\n'
        'language=en\n'
        'guioptions=gameOption1\n\n'
        '[kq6_probe]\n'
        'engineid=sci\n'
        'gameid=kq6\n'
        'description=King\'s Quest VI\n'
        'platform=pc\n'
        'language=en\n'
        'guioptions=gameOption1 gameOption2\n\n'
        '[queen_plain]\n'
        'engineid=queen\n'
        'gameid=queen\n'
        'description=Flight of the Amazon Queen\n'
        'platform=pc\n'
        'language=en\n',
      );
    });

    tearDown(() {
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    test('Queries SCUMM, Sky, and SCI buildEngineOptionsWidget options and persists overrides', () {
      final ffi = StammVMFfiService.instance;
      expect(ffi.ensureLoaded(customConfigPath: tempIniPath), isTrue);

      // 1. SCUMM (getExtraGuiOptions): original_gui + audio_override, empty enhancements filtered out
      const samGame = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: '',
      );
      final scummOpts = ffi.getExtraGuiOptionsForGame(
        samGame,
        customConfigPath: tempIniPath,
      );
      expect(scummOpts, isNotEmpty);
      expect(scummOpts.any((o) => o.configKey == 'enhancements'), isFalse);

      final origGui = scummOpts.firstWhere((o) => o.configKey == 'original_gui');
      expect(origGui.label, contains('original GUI'));
      expect(origGui.defaultState, isTrue);
      expect(origGui.value, isTrue);
      expect(origGui.isOverridden, isFalse);
      expect(origGui.isOriginalMenuOption, isTrue);

      final hydratedSam = samGame.copyWith(extraGuiOptions: scummOpts);
      expect(hydratedSam.usesOriginalMenu, isTrue);
      expect(hydratedSam.hasCustomOverrides, isFalse);

      // Toggle original_gui -> false, save to ConfMan, and verify roundtrip
      final disabledOrigSam = hydratedSam.updateExtraGuiOption('original_gui', false);
      expect(disabledOrigSam.usesOriginalMenu, isFalse);
      expect(disabledOrigSam.hasCustomOverrides, isTrue);
      ffi.saveGameOverrides(disabledOrigSam);

      expect(ffi.configHasKey('original_gui', domain: 'samnmax'), isTrue);
      expect(ffi.configGet('original_gui', domain: 'samnmax'), equals('false'));

      final reloadedScummOpts = ffi.getExtraGuiOptionsForGame(
        samGame,
        customConfigPath: tempIniPath,
      );
      final reloadedOrigGui =
          reloadedScummOpts.firstWhere((o) => o.configKey == 'original_gui');
      expect(reloadedOrigGui.value, isFalse);
      expect(reloadedOrigGui.isOverridden, isTrue);

      // Reset custom overrides -> removes key from ConfMan and restores default true
      final resetSam = disabledOrigSam.resetCustomOverrides();
      expect(resetSam.usesOriginalMenu, isTrue);
      expect(resetSam.hasCustomOverrides, isFalse);
      ffi.saveGameOverrides(resetSam);
      expect(ffi.configHasKey('original_gui', domain: 'samnmax'), isFalse);

      // 2. Beneath a Steel Sky: alt_intro
      const skyGame = Game(
        id: 'sky',
        engineId: 'sky',
        title: 'Beneath a Steel Sky',
        path: '',
      );
      final skyOpts = ffi.getExtraGuiOptionsForGame(
        skyGame,
        customConfigPath: tempIniPath,
      );
      expect(skyOpts.any((o) => o.configKey == 'alt_intro'), isTrue);

      // 3. SCI (buildEngineOptionsWidget CheckboxWidget probe fallback): originalsaveload
      const sciGame = Game(
        id: 'kq6_probe',
        engineId: 'sci',
        title: "King's Quest VI",
        path: '',
      );
      final sciOpts = ffi.getExtraGuiOptionsForGame(
        sciGame,
        customConfigPath: tempIniPath,
      );
      expect(sciOpts.any((o) => o.configKey == 'originalsaveload'), isTrue);
      final sciOrigSaveLoad =
          sciOpts.firstWhere((o) => o.configKey == 'originalsaveload');
      expect(sciOrigSaveLoad.isOriginalMenuOption, isTrue);
      // Verify temporary probe domain was cleaned up
      expect(ffi.configHasKey('gameid', domain: '__stammvm_opt_probe__'), isFalse);

      // 4. Flight of the Amazon Queen (no extra options) -> empty list
      const queenGame = Game(
        id: 'queen_plain',
        engineId: 'queen',
        title: 'Flight of the Amazon Queen',
        path: '',
      );
      final queenOpts = ffi.getExtraGuiOptionsForGame(
        queenGame,
        customConfigPath: tempIniPath,
      );
      expect(queenOpts, isEmpty);
    });
  });

  group('InGameViewportView Hotkey & Original Menu Routing', () {
    testWidgets(
        'Native-menu games (SCUMM original_gui=true, Sky, Queen, Gob, Grim) expose Game Menu in HUD & header, forward bare F5, and keep In-Game Options clean',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const scummGameWithOrigMenu = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: r'C:\NonExistent\SamNMax',
        extraGuiOptions: [
          ExtraGuiOption(
            configKey: 'original_gui',
            label: 'Enable the original GUI and Menu',
            tooltip: 'Allow the game to use the original save/load menu.',
            defaultState: true,
            value: true,
          ),
          ExtraGuiOption(
            configKey: 'audio_override',
            label: 'Load modded audio',
            defaultState: true,
            value: true,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: InGameViewportView(
            game: scummGameWithOrigMenu,
            settings: const AppSettings(),
            onExitToLibrary: () {},
          ),
        ),
      );
      await tester.pump();

      // Corner HUD pill exposes BOTH Game Menu (F5) and Menu (Ctrl+F5)
      expect(find.text('Game Menu (F5)'), findsOneWidget);
      expect(find.text('Menu (Ctrl+F5)'), findsOneWidget);
      expect(find.byKey(const ValueKey('f5_overlay_menu')), findsNothing);

      // Bare F5 must NOT open StammVM's pause overlay when original_gui is enabled
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();
      expect(find.byKey(const ValueKey('f5_overlay_menu')), findsNothing);

      // Ctrl+F5 MUST open StammVM's Global Main Menu overlay
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.f5);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.f5);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      expect(find.byKey(const ValueKey('f5_overlay_menu')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('overlay_original_menu_btn')),
        findsOneWidget,
      );

      // Switch to Options tab and verify nonsensical/startup-only items are omitted
      await tester.tap(find.text('Options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Skip Cutscene (Esc)'), findsNothing);
      expect(find.text('Send Spacebar'), findsNothing);
      expect(
        find.byKey(const ValueKey('ingame_extra_original_gui')),
        findsNothing,
      );
      expect(find.text('Display Aspect & Filter'), findsOneWidget);
      expect(find.text('Window Mode (F11)'), findsOneWidget);

      // Engines with built-in native F5 menus (Sky, Queen, Gob) forward bare F5 without needing extraGuiOptions
      for (final engineId in const ['sky', 'queen', 'gob']) {
        final nativeMenuGame = Game(
          id: engineId,
          engineId: engineId,
          title: 'Test $engineId',
          path: r'C:\NonExistent\Game',
        );
        expect(nativeMenuGame.supportsOriginalInGameMenu, isTrue);
        expect(nativeMenuGame.originalMenuShortcut?.label, equals('F5'));

        await tester.pumpWidget(
          MaterialApp(
            home: InGameViewportView(
              key: ValueKey('vp_$engineId'),
              game: nativeMenuGame,
              settings: const AppSettings(),
              onExitToLibrary: () {},
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Game Menu (F5)'), findsOneWidget);
        expect(find.text('Menu (Ctrl+F5)'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.f5);
        await tester.pump();
        expect(find.byKey(const ValueKey('f5_overlay_menu')), findsNothing);
      }

      // When original_gui is disabled pre-launch, bare F5 opens StammVM's overlay
      final scummOrigDisabled =
          scummGameWithOrigMenu.updateExtraGuiOption('original_gui', false);
      expect(scummOrigDisabled.supportsOriginalInGameMenu, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: InGameViewportView(
            key: const ValueKey('vp_orig_disabled'),
            game: scummOrigDisabled,
            settings: const AppSettings(),
            onExitToLibrary: () {},
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('f5_overlay_menu')), findsNothing);
      expect(find.text('Menu (F5)'), findsOneWidget);
      expect(find.text('Game Menu (F5)'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byKey(const ValueKey('f5_overlay_menu')), findsOneWidget);
    });
  });

  group('PrintedSpecSticker ExtraEngineOptionsBand Responsive & Group Tests', () {
    testWidgets(
        'Renders cleanly at 1280x800, 900x720, and 390x844 mobile portrait and enforces groupLeaderId enablement',
        (WidgetTester tester) async {
      final stamped = <(String, String)>[];

      var game = const Game(
        id: 'comi',
        engineId: 'scumm',
        title: 'The Curse of Monkey Island',
        path: r'C:\Games\COMI',
        extraGuiOptions: [
          ExtraGuiOption(
            configKey: 'original_gui',
            label: 'Enable the original GUI and Menu',
            tooltip: 'Use original in-game interface and F5 menu.',
            defaultState: true,
            value: true,
          ),
          ExtraGuiOption(
            configKey: 'leader_opt',
            label: 'Enable custom graphics pack',
            defaultState: false,
            value: false,
            groupId: 1,
            groupLeaderId: 1,
          ),
          ExtraGuiOption(
            configKey: 'follower_opt',
            label: 'Enable HD lighting & shadows in cutscenes',
            defaultState: true,
            value: true,
            groupId: 1,
            groupLeaderId: 0,
          ),
        ],
      );

      for (final (size, isDesktop, isMobilePortrait) in const [
        (Size(1280, 800), true, false),
        (Size(900, 720), true, false),
        (Size(390, 844), false, true),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PrintedSpecSticker(
                  game: game,
                  isDesktop: isDesktop,
                  isLandscapeCompact: false,
                  isPortraitMobile: isMobilePortrait,
                  onStampOption: (f, v) => stamped.add((f, v)),
                  onResetOverrides: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('extra_engine_options_band')),
          findsOneWidget,
        );
        expect(find.text('F5'), findsOneWidget);
        expect(find.text('Original Menu'), findsOneWidget);
        expect(find.text('Ctrl+F5'), findsOneWidget);
        expect(find.text('StammVM Menu'), findsOneWidget);
      }

      addTearDown(tester.view.resetPhysicalSize);

      // Follower option should ignore taps while leader_opt is false
      stamped.clear();
      await tester.tap(find.byKey(const ValueKey('extra_opt_follower_opt')));
      await tester.pump();
      expect(stamped, isEmpty);

      // Tapping leader_opt emits ('extra:leader_opt', 'true')
      await tester.tap(find.byKey(const ValueKey('extra_opt_leader_opt')));
      await tester.pump();
      expect(stamped, equals([('extra:leader_opt', 'true')]));

      // Once leader_opt is enabled, follower_opt becomes interactive
      game = game.updateExtraGuiOption('leader_opt', true);
      stamped.clear();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: PrintedSpecSticker(
                game: game,
                isDesktop: true,
                isLandscapeCompact: false,
                isPortraitMobile: false,
                onStampOption: (f, v) => stamped.add((f, v)),
                onResetOverrides: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('extra_opt_follower_opt')));
      await tester.pump();
      expect(stamped, equals([('extra:follower_opt', 'false')]));

      // Plain game without extraGuiOptions hides ExtraEngineOptionsBand completely
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrintedSpecSticker(
                game: const Game(
                  id: 'queen',
                  engineId: 'queen',
                  title: 'Flight of the Amazon Queen',
                  path: r'C:\Games\Queen',
                ),
                isDesktop: true,
                isLandscapeCompact: false,
                isPortraitMobile: false,
                onStampOption: (f, v) {},
                onResetOverrides: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('extra_engine_options_band')),
        findsNothing,
      );
    });
  });
}
