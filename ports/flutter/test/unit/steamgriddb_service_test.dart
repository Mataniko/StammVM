import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stammvm_mobile/data/services/artwork_cache_service.dart';
import 'package:stammvm_mobile/data/services/steamgriddb_service.dart';
import 'package:stammvm_mobile/models/game.dart';
import 'package:stammvm_mobile/models/steamgriddb_models.dart';

void main() {
  group('SteamGridDBService', () {
    test('sends Authorization Bearer header on every API request', () async {
      final capturedAuthHeaders = <String?>[];
      final capturedAcceptHeaders = <String?>[];

      final mockClient = MockClient((request) async {
        capturedAuthHeaders.add(request.headers['Authorization']);
        capturedAcceptHeaders.add(request.headers['Accept']);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 5246,
                'name': 'DOOM',
                'types': ['steam'],
                'verified': true,
              },
            ],
          }),
          200,
        );
      });

      final service = SteamGridDBService(
        apiKey: 'test-key',
        client: mockClient,
      );

      final validation = await service.validateApiKey();
      expect(validation.valid, isTrue);
      expect(validation.error, isNull);

      final results = await service.searchGames('doom');
      expect(results, hasLength(1));
      expect(results.first.id, 5246);

      expect(capturedAuthHeaders, everyElement('Bearer test-key'));
      expect(capturedAcceptHeaders, everyElement('application/json'));
    });

    test('title matching prefers original over Remastered', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 2002,
                'name': 'Day of the Tentacle Remastered',
                'types': ['steam'],
                'verified': true,
                'release_date': 1458604800, // 2016
              },
              {
                'id': 1001,
                'name': 'Day of the Tentacle',
                'types': ['steam'],
                'verified': true,
                'release_date': 741052800, // 1993
              },
            ],
          }),
          200,
        );
      });

      final service = SteamGridDBService(
        apiKey: 'test-api-key',
        client: mockClient,
      );

      const game = Game(
        id: 'tentacle',
        engineId: 'scumm',
        title: 'Day of the Tentacle (CD/DOS/English)',
        path: '/games/tentacle',
      );

      final match = await service.findBestMatch(game);
      expect(match, isNotNull);
      expect(match!.id, 1001);
      expect(match.name, 'Day of the Tentacle');
    });

    test('title matching prefers Beneath a Steel Sky over Beyond a Steel Sky',
        () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 9002,
                'name': 'Beyond a Steel Sky',
                'types': ['steam'],
                'verified': true,
                'release_date': 1594857600, // 2020
              },
              {
                'id': 9001,
                'name': 'Beneath a Steel Sky',
                'types': ['steam'],
                'verified': true,
                'release_date': 762480000, // 1994
              },
            ],
          }),
          200,
        );
      });

      final service = SteamGridDBService(
        apiKey: 'test-api-key',
        client: mockClient,
      );

      const game = Game(
        id: 'sky',
        engineId: 'sky',
        title: 'Beneath a Steel Sky (CD/DOS/English)',
        path: '/games/sky',
      );

      final match = await service.findBestMatch(game);
      expect(match, isNotNull);
      expect(match!.id, 9001);
      expect(match.name, 'Beneath a Steel Sky');
    });

    test('title matching falls back to prefix before colon', () async {
      final queriedPaths = <String>[];
      final mockClient = MockClient((request) async {
        queriedPaths.add(Uri.decodeComponent(request.url.path));
        if (request.url.path.contains('Perils')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {
                'id': 4444,
                'name': "King's Quest IV: The Perils of Rosella",
                'types': ['steam'],
                'verified': true,
                'release_date': 589075200, // 1988
              },
            ],
          }),
          200,
        );
      });

      final service = SteamGridDBService(
        apiKey: 'test-api-key',
        client: mockClient,
      );

      const game = Game(
        id: 'kq4',
        engineId: 'sci',
        title: "King's Quest IV: The Perils of Rosella (DOS/English)",
        path: '/games/kq4',
      );

      final match = await service.findBestMatch(game);
      expect(match, isNotNull);
      expect(match!.id, 4444);
      expect(queriedPaths, hasLength(2));
      expect(queriedPaths[0], endsWith("King's Quest IV: The Perils of Rosella"));
      expect(queriedPaths[1], endsWith("King's Quest IV"));
    });

    test('knownGameIds override bypasses autocomplete search', () async {
      var requestCount = 0;
      final mockClient = MockClient((request) async {
        requestCount++;
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final service = SteamGridDBService(
        apiKey: 'test-api-key',
        client: mockClient,
        knownGameIds: const {'lure': 12345},
      );

      const game = Game(
        id: 'lure',
        engineId: 'lure',
        title: 'Lure of the Temptress (VGA/DOS/English)',
        path: '/games/lure',
      );

      final match = await service.findBestMatch(game);
      expect(match, isNotNull);
      expect(match!.id, 12345);
      expect(match.verified, isTrue);
      expect(requestCount, 0);
    });

    test('handles 401, 404, and 429 HTTP errors cleanly', () async {
      final client401 = MockClient(
        (_) async => http.Response('{"success":false,"errors":["Unauthorized"]}', 401),
      );
      final service401 = SteamGridDBService(
        apiKey: 'bad-test-key',
        client: client401,
      );
      final val401 = await service401.validateApiKey();
      expect(val401.valid, isFalse);
      expect(val401.error, contains('401'));
      expect(await service401.searchGames('monkey'), isEmpty);
      expect(service401.lastStatusCode, 401);

      final client404 = MockClient(
        (_) async => http.Response('{"success":false,"errors":["Not Found"]}', 404),
      );
      final service404 = SteamGridDBService(
        apiKey: 'test-api-key',
        client: client404,
      );
      expect(await service404.getHeroes(999999), isEmpty);
      expect(service404.lastStatusCode, 404);

      final client429 = MockClient(
        (_) async => http.Response('{"success":false,"errors":["Rate limit"]}', 429),
      );
      final service429 = SteamGridDBService(
        apiKey: 'test-api-key',
        client: client429,
      );
      final val429 = await service429.validateApiKey();
      expect(val429.valid, isFalse);
      expect(val429.error, contains('429'));
      expect(await service429.getGrids(1234), isEmpty);
      expect(service429.lastStatusCode, 429);
    });
  });

  group('ArtworkCacheService', () {
    late Directory tempRoot;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('stammvm_sgdb_test_');
    });

    tearDown(() {
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    test(
        'fetches hero.png, logo.png, cover.jpg, and sgdb_meta.json, and skips network on second call with forceRefresh: false',
        () async {
      var httpRequestCount = 0;
      final fakePngBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final fakeLogoBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 4, 5, 6]);
      final fakeJpgBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 7, 8, 9]);

      final mockClient = MockClient((request) async {
        httpRequestCount++;
        final url = request.url.toString();

        if (url.contains('/search/autocomplete/')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 777,
                  'name': 'Lure of the Temptress',
                  'types': ['steam'],
                  'verified': true,
                  'release_date': 707356800, // 1992
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('/heroes/game/777')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 11,
                  'score': 5,
                  'style': 'alternate',
                  'width': 1920,
                  'height': 620,
                  'nsfw': false,
                  'humor': false,
                  'mime': 'image/png',
                  'url': 'https://cdn.example.test/hero_low.png',
                  'thumb': 'https://cdn.example.test/hero_low_t.png',
                },
                {
                  'id': 12,
                  'score': 42,
                  'style': 'blurred',
                  'width': 1920,
                  'height': 620,
                  'nsfw': false,
                  'humor': false,
                  'mime': 'image/png',
                  'url': 'https://cdn.example.test/hero_top.png',
                  'thumb': 'https://cdn.example.test/hero_top_t.png',
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('/logos/game/777')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 21,
                  'score': 18,
                  'style': 'official',
                  'width': 800,
                  'height': 300,
                  'nsfw': false,
                  'humor': false,
                  'mime': 'image/png',
                  'url': 'https://cdn.example.test/logo_top.png',
                  'thumb': 'https://cdn.example.test/logo_top_t.png',
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('/grids/game/777')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 31,
                  'score': 29,
                  'style': 'alternate',
                  'width': 600,
                  'height': 900,
                  'nsfw': false,
                  'humor': false,
                  'mime': 'image/jpeg',
                  'url': 'https://cdn.example.test/cover_top.jpg',
                  'thumb': 'https://cdn.example.test/cover_top_t.jpg',
                },
              ],
            }),
            200,
          );
        }
        if (url == 'https://cdn.example.test/hero_top.png') {
          return http.Response.bytes(fakePngBytes, 200);
        }
        if (url == 'https://cdn.example.test/logo_top.png') {
          return http.Response.bytes(fakeLogoBytes, 200);
        }
        if (url == 'https://cdn.example.test/cover_top.jpg') {
          return http.Response.bytes(fakeJpgBytes, 200);
        }

        return http.Response('Not found', 404);
      });

      final cacheService = ArtworkCacheService(
        overrideCacheRoot: tempRoot,
        httpClient: mockClient,
      );

      const game = Game(
        id: 'lure',
        engineId: 'lure',
        title: 'Lure of the Temptress (VGA/DOS/English)',
        path: '/games/lure',
      );

      final firstResult = await cacheService.fetchAndCacheArtwork(
        game: game,
        apiKey: 'test-api-key',
      );
      expect(firstResult, isTrue);
      expect(httpRequestCount, greaterThan(0));

      final sep = Platform.pathSeparator;
      final gameDir = Directory('${tempRoot.path}${sep}lure');
      final heroFile = File('${gameDir.path}${sep}hero.png');
      final logoFile = File('${gameDir.path}${sep}logo.png');
      final coverFile = File('${gameDir.path}${sep}cover.jpg');
      final metaFile = File('${gameDir.path}${sep}sgdb_meta.json');

      expect(heroFile.existsSync(), isTrue);
      expect(heroFile.readAsBytesSync(), fakePngBytes);
      expect(logoFile.existsSync(), isTrue);
      expect(logoFile.readAsBytesSync(), fakeLogoBytes);
      expect(coverFile.existsSync(), isTrue);
      expect(coverFile.readAsBytesSync(), fakeJpgBytes);
      expect(metaFile.existsSync(), isTrue);

      final meta = cacheService.readMeta('lure');
      expect(meta, isNotNull);
      expect(meta!.sgdbGameId, 777);
      expect(meta.sgdbName, 'Lure of the Temptress');
      expect(meta.selectedAssetIds['hero'], 12);
      expect(meta.selectedAssetIds['logo'], 21);
      expect(meta.selectedAssetIds['grid'], 31);

      // Second call with forceRefresh: false must make 0 HTTP requests.
      final countBeforeSecondCall = httpRequestCount;
      final secondResult = await cacheService.fetchAndCacheArtwork(
        game: game,
        apiKey: 'test-api-key',
        forceRefresh: false,
      );
      expect(secondResult, isFalse);
      expect(httpRequestCount, countBeforeSecondCall);

      // Pinning a new hero in a different format replaces stale hero.png and updates meta.
      final fakeWebpBytes = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 9, 9]);
      final pinClient = MockClient((request) async {
        if (request.url.toString() == 'https://cdn.example.test/hero_alt.webp') {
          return http.Response.bytes(fakeWebpBytes, 200);
        }
        return http.Response('Not found', 404);
      });
      final pinService = ArtworkCacheService(
        overrideCacheRoot: tempRoot,
        httpClient: pinClient,
      );
      final pinned = await pinService.saveSelectedAsset(
        gameId: 'lure',
        sgdbGame: const SgdbGame(id: 777, name: 'Lure of the Temptress', verified: true),
        type: SgdbAssetType.hero,
        asset: const SgdbAsset(
          id: 99,
          score: 50,
          style: 'material',
          width: 1920,
          height: 620,
          nsfw: false,
          humor: false,
          mime: 'image/webp',
          url: 'https://cdn.example.test/hero_alt.webp',
          thumb: 'https://cdn.example.test/hero_alt_t.webp',
        ),
        apiKey: 'test-api-key',
      );
      expect(pinned, isTrue);
      expect(heroFile.existsSync(), isFalse);
      final newHeroFile = File('${gameDir.path}${sep}hero.webp');
      expect(newHeroFile.existsSync(), isTrue);
      expect(newHeroFile.readAsBytesSync(), fakeWebpBytes);

      final updatedMeta = pinService.readMeta('lure');
      expect(updatedMeta, isNotNull);
      expect(updatedMeta!.selectedAssetIds['hero'], 99);
      expect(updatedMeta.selectedAssetIds['logo'], 21);
      expect(updatedMeta.selectedAssetIds['grid'], 31);
    });
  });
}
