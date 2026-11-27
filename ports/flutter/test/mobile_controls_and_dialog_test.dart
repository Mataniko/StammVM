import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/views/desktop/desktop_hero_detail_view.dart';
import 'package:stammvm_mobile/views/ingame/ingame_canvas_surface.dart';
import 'package:stammvm_mobile/views/ingame/mobile_gamepad_overlay.dart';
import 'package:stammvm_mobile/views/ingame_viewport_view.dart';

void main() {
  group('GameSettingsDialog', () {
    testWidgets(
        'opens from hero_game_settings_btn, stamps options, resets custom overrides, and enforces two-step Remove Game confirmation',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const samGame = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: r'C:\Games\SamNMax',
        platform: 'DOS',
        extra: 'CD-ROM',
      );

      final stamped = <(String, String)>[];
      var resetCount = 0;
      var removeCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopHeroDetailView(
              game: samGame,
              onLaunchGame: (_) {},
              onUpdateGameOption: (field, value) =>
                  stamped.add((field, value)),
              onResetCustomOverrides: () => resetCount++,
              onRemoveGame: () => removeCount++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open GameSettingsDialog from hero_game_settings_btn
      expect(find.byKey(const ValueKey('game_settings_dialog')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('game_settings_dialog')), findsOneWidget);
      expect(find.text('Using global defaults'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reset_custom_overrides_btn')),
        findsNothing,
      );

      // Stamp VIDEO FILTER -> STRETCH and SOUND HARDWARE -> MT-32
      await tester.tap(find.text('STRETCH'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('MT-32'));
      await tester.pumpAndSettle();

      expect(
        stamped,
        equals([('videoFilter', 'STRETCH'), ('soundHardware', 'MT-32')]),
      );
      expect(find.text('2 custom overrides'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reset_custom_overrides_btn')),
        findsOneWidget,
      );

      // Reset custom overrides
      await tester.tap(
        find.byKey(const ValueKey('reset_custom_overrides_btn')),
      );
      await tester.pumpAndSettle();
      expect(resetCount, 1);
      expect(find.text('Using global defaults'), findsOneWidget);

      // Two-step Remove Game confirmation: Cancel does not remove, Confirm removes & closes dialog
      await tester.tap(find.byKey(const ValueKey('remove_game_btn')));
      await tester.pumpAndSettle();
      expect(removeCount, 0);
      expect(
        find.byKey(const ValueKey('confirm_remove_game_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('cancel_remove_game_btn')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('cancel_remove_game_btn')));
      await tester.pumpAndSettle();
      expect(removeCount, 0);
      expect(find.byKey(const ValueKey('remove_game_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('remove_game_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm_remove_game_btn')));
      await tester.pumpAndSettle();
      expect(removeCount, 1);
      expect(find.byKey(const ValueKey('game_settings_dialog')), findsNothing);
    });

    testWidgets('displays Subtitles Only (Floppy) for hasNoSpeech games',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      const lureGame = Game(
        id: 'lure',
        engineId: 'lure',
        title: 'Lure of the Temptress',
        path: r'C:\Games\Lure',
        platform: 'DOS',
        extra: 'VGA',
        guiOptions: 'sndNoSpeech vga lang_English plat_dos',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopHeroDetailView(
              game: lureGame,
              onLaunchGame: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Not shown on the decluttered hero stage
      expect(find.text('Subtitles Only (Floppy)'), findsNothing);

      // Shown inside GameSettingsDialog
      await tester.tap(find.byKey(const ValueKey('hero_game_settings_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Subtitles Only (Floppy)'), findsOneWidget);
      expect(find.text('VOICE + SUBS'), findsNothing);
    });
  });

  group('InGameCanvasSurface TRACKPAD drag-mode', () {
    testWidgets(
        '1-finger drag moves cursor via onMouseMove without mouse button down; quick tap emits down then up',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final moves = <(int, int)>[];
      final buttons = <({bool down, int x, int y, int button})>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InGameCanvasSurface(
              frameImage: null,
              frameWidth: 320,
              frameHeight: 200,
              videoFilter: '4:3 PIXEL',
              isOverlayOpen: false,
              isTrackpadMode: true,
              gameCleanTitle: 'Sam & Max Hit the Road',
              accentColor: const Color(0xFFE5A46B),
              onRequestKeyboardFocus: () {},
              onMouseMove: (x, y) => moves.add((x, y)),
              onMouseButton: ({
                required bool down,
                required int x,
                required int y,
                required int button,
              }) =>
                  buttons.add((down: down, x: x, y: y, button: button)),
              onMouseWheel: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      final center = tester.getCenter(find.byType(InGameCanvasSurface));

      // 1. 1-finger drag (>8px threshold) moves cursor via onMouseMove WITHOUT calling onMouseButton(down: true)
      final dragGesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 20));
      await dragGesture.moveBy(const Offset(30, 15));
      await tester.pump(const Duration(milliseconds: 20));
      await dragGesture.moveBy(const Offset(20, 10));
      await tester.pump(const Duration(milliseconds: 20));
      await dragGesture.up();
      await tester.pump(const Duration(milliseconds: 60));

      expect(moves, isNotEmpty);
      expect(buttons, isEmpty);

      final lastDragPos = moves.last;
      expect(lastDragPos.$1, greaterThan(160));
      expect(lastDragPos.$2, greaterThan(100));

      // 2. Quick tap (<240ms, <8px movement) emits onMouseButton(down: true) then onMouseButton(down: false)
      moves.clear();
      final tapGesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 30));
      await tapGesture.up();
      await tester.pump();

      expect(
        buttons.where((b) => b.down && b.button == 1).length,
        1,
      );

      // Pump past the 45ms quick-click release delay
      await tester.pump(const Duration(milliseconds: 60));
      expect(buttons.length, 2);
      expect(buttons[0].down, isTrue);
      expect(buttons[0].button, 1);
      expect(buttons[1].down, isFalse);
      expect(buttons[1].button, 1);

      // 3. Dragging in the black pillarbox margin (left edge) also steers the cursor
      moves.clear();
      final marginDrag = await tester.startGesture(const Offset(10, 300));
      await tester.pump(const Duration(milliseconds: 20));
      await marginDrag.moveBy(const Offset(-20, -10));
      await tester.pump(const Duration(milliseconds: 20));
      await marginDrag.up();
      await tester.pump(const Duration(milliseconds: 60));
      expect(moves, isNotEmpty);

      // 4. Corner L / R click pad emits left (1) and right (2) clicks
      buttons.clear();
      await tester.tap(find.byKey(const ValueKey('trackpad_right_click_btn')));
      await tester.pump();
      expect(buttons.where((b) => b.down && b.button == 2).length, 1);
      expect(buttons.where((b) => !b.down && b.button == 2).length, 1);
    });
  });

  group('MobileGamepadOverlay & Mobile HUD Controls', () {
    testWidgets(
        'hud_gamepad_toggle_btn and hud_keyboard_toggle_btn render cleanly at 390x844 and 844x390 with zero overflows',
        (WidgetTester tester) async {
      const testGame = Game(
        id: 'samnmax',
        engineId: 'scumm',
        title: 'Sam & Max Hit the Road',
        path: r'C:\Games\SamNMax',
        platform: 'DOS',
        extra: 'CD-ROM',
      );

      for (final size in const [Size(390, 844), Size(844, 390)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: InGameViewportView(
              key: ValueKey('viewport_${size.width}x${size.height}'),
              game: testGame,
              settings: const AppSettings(),
              onExitToLibrary: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        expect(
          find.byKey(const ValueKey('hud_gamepad_toggle_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('hud_keyboard_toggle_btn')),
          findsOneWidget,
        );

        // Toggle virtual gamepad on
        await tester.tap(find.byKey(const ValueKey('hud_gamepad_toggle_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(MobileGamepadOverlay), findsOneWidget);
        expect(
          find.byKey(const ValueKey('mobile_gamepad_dpad')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('mobile_gamepad_buttons')),
          findsOneWidget,
        );

        // Toggle soft keyboard on and off
        await tester.tap(find.byKey(const ValueKey('hud_keyboard_toggle_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('hud_keyboard_toggle_btn')));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
    });

    testWidgets(
        'MobileGamepadOverlay emits face button, D-pad, axis, and arrow-key fallback events',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final buttonEvents = <({int button, bool down})>[];
      final axisEvents = <({int axis, int value})>[];
      final keyEvents = <({bool down, int keycode, int ascii})>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                MobileGamepadOverlay(
                  accentColor: const Color(0xFFE5A46B),
                  onGamepadButton: (button, {required bool down}) =>
                      buttonEvents.add((button: button, down: down)),
                  onGamepadAxis: (axis, value) =>
                      axisEvents.add((axis: axis, value: value)),
                  onKeyFallback: ({
                    required bool down,
                    required int keycode,
                    int ascii = 0,
                  }) =>
                      keyEvents.add((
                    down: down,
                    keycode: keycode,
                    ascii: ascii,
                  )),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // 1. Press & release A button
      final aCenter = tester.getCenter(find.byKey(const ValueKey('gamepad_btn_a')));
      final aGesture = await tester.startGesture(aCenter);
      await tester.pump();
      await aGesture.up();
      await tester.pump();

      expect(
        buttonEvents,
        containsAllInOrder([
          (button: ScummVmJoyButton.a, down: true),
          (button: ScummVmJoyButton.a, down: false),
        ]),
      );

      // 2. Drag virtual D-pad to the right -> emits positive X axis, dpadRight, and Right Arrow key fallback (275)
      buttonEvents.clear();
      axisEvents.clear();
      keyEvents.clear();

      final dpadCenter =
          tester.getCenter(find.byKey(const ValueKey('mobile_gamepad_dpad')));
      final dpadGesture = await tester.startGesture(dpadCenter);
      await tester.pump();
      await dpadGesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await dpadGesture.up();
      await tester.pump();

      expect(
        axisEvents.any(
          (e) => e.axis == ScummVmJoyAxis.leftStickX && e.value > 10000,
        ),
        isTrue,
      );
      expect(
        buttonEvents,
        containsAllInOrder([
          (button: ScummVmJoyButton.dpadRight, down: true),
          (button: ScummVmJoyButton.dpadRight, down: false),
        ]),
      );
      expect(
        keyEvents,
        containsAllInOrder([
          (down: true, keycode: 275, ascii: 0),
          (down: false, keycode: 275, ascii: 0),
        ]),
      );
    });
  });
}
