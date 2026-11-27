import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stammvm_mobile/data/services/steamgriddb_service.dart';
import 'package:stammvm_mobile/models/app_settings.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/models/steamgriddb_models.dart';
import 'package:stammvm_mobile/views/desktop/widgets/artwork_picker_dialog.dart';
import 'package:stammvm_mobile/views/desktop/widgets/game_settings_dialog.dart';
import 'package:stammvm_mobile/views/settings_view.dart';

void main() {
  const sampleGame = Game(
    id: 'monkey',
    engineId: 'scumm',
    title: 'The Secret of Monkey Island (CD/DOS/English)',
    path: '/games/monkey',
  );

  group('SettingsView SteamGridDB Card', () {
    testWidgets(
      'renders API key field, toggles visibility, persists settings, and triggers callbacks',
      (tester) async {
        AppSettings? latestSettings;
        var downloadCalled = false;
        var clearCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SettingsView(
                settings: const AppSettings(),
                onSettingsChanged: (s) => latestSettings = s,
                onValidateApiKey: (key) async => (valid: true, error: null),
                onDownloadMissingArtwork: ({onProgress}) async {
                  downloadCalled = true;
                  onProgress?.call(1, 2);
                  onProgress?.call(2, 2);
                  return 2;
                },
                onClearArtworkCache: () async {
                  clearCalled = true;
                },
              ),
            ),
          ),
        );

        final apiKeyFieldFinder =
            find.byKey(const ValueKey('settings_sgdb_api_key_field'));
        await tester.scrollUntilVisible(
          apiKeyFieldFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(apiKeyFieldFinder, findsOneWidget);

        // Initially obscured
        final initialField = tester.widget<TextField>(apiKeyFieldFinder);
        expect(initialField.obscureText, isTrue);

        // Toggle visibility
        await tester.tap(
          find.byKey(const ValueKey('settings_sgdb_toggle_key_visibility')),
        );
        await tester.pump();
        final revealedField = tester.widget<TextField>(apiKeyFieldFinder);
        expect(revealedField.obscureText, isFalse);

        // Enter dummy API key & verify persistence callback
        await tester.enterText(apiKeyFieldFinder, 'test_dummy_key_123');
        await tester.pump();
        expect(latestSettings?.steamGridDbApiKey, 'test_dummy_key_123');

        // Tap Test Key button and verify valid status
        await tester.tap(find.byKey(const ValueKey('settings_sgdb_test_key_btn')));
        await tester.pumpAndSettle();
        expect(find.text('API key valid'), findsOneWidget);

        // Toggle auto-fetch switch
        final autoFetchFinder =
            find.byKey(const ValueKey('settings_sgdb_autofetch_switch'));
        await tester.scrollUntilVisible(
          autoFetchFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(autoFetchFinder);
        await tester.pump();
        expect(latestSettings?.autoFetchArtwork, isFalse);

        // Tap Download Missing Artwork
        final downloadBtnFinder =
            find.byKey(const ValueKey('settings_sgdb_download_all_btn'));
        await tester.scrollUntilVisible(
          downloadBtnFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(downloadBtnFinder);
        await tester.pumpAndSettle();
        expect(downloadCalled, isTrue);
        expect(find.text('Updated 2 games'), findsOneWidget);

        // Tap Clear Cache
        await tester.tap(
          find.byKey(const ValueKey('settings_sgdb_clear_cache_btn')),
        );
        await tester.pumpAndSettle();
        expect(clearCalled, isTrue);
        expect(find.text('Artwork cache cleared'), findsOneWidget);
      },
    );
  });

  group('GameSettingsDialog SteamGridDB section', () {
    testWidgets('shows API-key-required hint and disables buttons when key is empty',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameSettingsDialog(
              game: sampleGame,
              isDesktop: true,
              isPortraitMobile: false,
              onStampOption: (_, __) {},
              onResetOverrides: () {},
              steamGridDbApiKey: '',
              onFetchArtwork: ({bool forceRefresh = false}) async => true,
            ),
          ),
        ),
      );

      final fetchBtnFinder =
          find.byKey(const ValueKey('game_settings_fetch_art_btn'));
      final chooseBtnFinder =
          find.byKey(const ValueKey('game_settings_choose_art_btn'));

      await tester.scrollUntilVisible(
        fetchBtnFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(fetchBtnFinder, findsOneWidget);
      expect(chooseBtnFinder, findsOneWidget);
      expect(
        find.text('Add SteamGridDB API key in Global Settings'),
        findsOneWidget,
      );

      final fetchBtn = tester.widget<OutlinedButton>(fetchBtnFinder);
      final chooseBtn = tester.widget<OutlinedButton>(chooseBtnFinder);
      expect(fetchBtn.onPressed, isNull);
      expect(chooseBtn.onPressed, isNull);
    });

    testWidgets('calls onFetchArtwork when API key is configured',
        (tester) async {
      var fetchCalled = false;
      var receivedForceRefresh = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameSettingsDialog(
              game: sampleGame,
              isDesktop: true,
              isPortraitMobile: false,
              onStampOption: (_, __) {},
              onResetOverrides: () {},
              steamGridDbApiKey: 'dummy_test_key',
              onFetchArtwork: ({bool forceRefresh = false}) async {
                fetchCalled = true;
                receivedForceRefresh = forceRefresh;
                return true;
              },
            ),
          ),
        ),
      );

      final fetchBtnFinder =
          find.byKey(const ValueKey('game_settings_fetch_art_btn'));
      await tester.scrollUntilVisible(
        fetchBtnFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        find.text('Add SteamGridDB API key in Global Settings'),
        findsNothing,
      );

      await tester.tap(fetchBtnFinder);
      await tester.pumpAndSettle();

      expect(fetchCalled, isTrue);
      expect(receivedForceRefresh, isTrue);
      expect(find.text('Artwork updated'), findsOneWidget);
    });
  });

  group('ArtworkPickerDialog', () {
    testWidgets(
      'pre-fills search bar with cleanTitle, renders mocked candidates, and triggers selection callback',
      (tester) async {
        final mockClient = MockClient((request) async {
          final path = request.url.path;
          if (path.contains('/search/autocomplete/')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 4201,
                    'name': 'The Secret of Monkey Island',
                    'types': ['steam'],
                    'verified': true,
                    'release_date': 654739200,
                  },
                ],
              }),
              200,
            );
          }
          if (path.contains('/heroes/game/4201')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 9001,
                    'score': 42,
                    'style': 'alternate',
                    'width': 1920,
                    'height': 620,
                    'nsfw': false,
                    'humor': false,
                    'mime': 'image/png',
                    'url': 'https://example.invalid/hero_9001.png',
                    'thumb': '',
                  },
                ],
              }),
              200,
            );
          }
          if (path.contains('/logos/game/4201')) {
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
            );
          }
          if (path.contains('/grids/game/4201')) {
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final service = SteamGridDBService(
          apiKey: 'dummy_test_key',
          client: mockClient,
        );
        addTearDown(service.dispose);

        var artworkUpdatedCalled = false;
        SgdbAsset? selectedAsset;
        SgdbAssetType? selectedType;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ArtworkPickerDialog(
                game: sampleGame,
                apiKey: 'dummy_test_key',
                service: service,
                onArtworkUpdated: () => artworkUpdatedCalled = true,
                onSelectAsset: (sgdbGame, type, asset) async {
                  selectedAsset = asset;
                  selectedType = type;
                  return true;
                },
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Search bar pre-filled with cleanTitle
        final searchField = tester.widget<TextField>(
          find.byKey(const ValueKey('artwork_picker_search_field')),
        );
        expect(searchField.controller?.text, 'The Secret of Monkey Island');

        // Candidate rendered with score & dimensions
        expect(find.text('★ 42'), findsOneWidget);
        expect(find.text('1920×620'), findsOneWidget);

        // Tap candidate and verify callback + confirmation badge
        await tester.tap(find.byKey(const ValueKey('artwork_candidate_9001')));
        await tester.pumpAndSettle();

        expect(artworkUpdatedCalled, isTrue);
        expect(selectedAsset?.id, 9001);
        expect(selectedType, SgdbAssetType.hero);
        expect(find.text('✓ Saved'), findsOneWidget);
      },
    );
  });
}
