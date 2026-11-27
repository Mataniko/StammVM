import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

import '../../models/game.dart';
import '../../models/steamgriddb_models.dart';
import 'stammvm_ffi_service.dart';
import 'steamgriddb_service.dart';

/// Cross-platform local disk cache for SteamGridDB artwork assets.
class ArtworkCacheService {
  static final ArtworkCacheService instance = ArtworkCacheService._();

  static const List<String> _imageExtensions = [
    'png',
    'jpg',
    'jpeg',
    'webp',
    'bmp',
    'ico',
  ];

  final Directory? _overrideCacheRoot;
  final http.Client? _httpClient;
  final Map<String, int> _knownGameIds;
  final Set<String> _inFlightGameIds = <String>{};

  ArtworkCacheService._()
      : _overrideCacheRoot = null,
        _httpClient = null,
        _knownGameIds = const {};

  /// Injectable constructor for unit tests or custom cache roots.
  ArtworkCacheService({
    Directory? overrideCacheRoot,
    http.Client? httpClient,
    Map<String, int> knownGameIds = const {},
  })  : _overrideCacheRoot = overrideCacheRoot,
        _httpClient = httpClient,
        _knownGameIds = knownGameIds;

  /// Resolves the platform-appropriate writable `media_cache` directory.
  /// Returns `null` on web where no local POSIX filesystem exists.
  static Directory? resolveWritableCacheRoot() {
    if (kIsWeb) return null;

    final sep = Platform.pathSeparator;
    final env = Platform.environment;

    if (Platform.isWindows) {
      final localAppData = env['LOCALAPPDATA']?.trim();
      if (localAppData != null && localAppData.isNotEmpty) {
        return Directory('$localAppData${sep}StammVM${sep}media_cache');
      }
      final appData = env['APPDATA']?.trim();
      if (appData != null && appData.isNotEmpty) {
        return Directory('$appData${sep}StammVM${sep}media_cache');
      }
    } else if (Platform.isMacOS) {
      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory(
          '$home${sep}Library${sep}Application Support${sep}StammVM${sep}media_cache',
        );
      }
    } else if (Platform.isLinux) {
      final xdgCache = env['XDG_CACHE_HOME']?.trim();
      if (xdgCache != null && xdgCache.isNotEmpty) {
        return Directory('$xdgCache${sep}stammvm${sep}media_cache');
      }
      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory('$home$sep.cache${sep}stammvm${sep}media_cache');
      }
    } else {
      // Android / iOS / other platforms: prefer ConfMan savepath parent.
      try {
        if (StammVMFfiService.instance.isAvailable) {
          final savePath = StammVMFfiService.instance.configGet('savepath');
          if (savePath != null && savePath.trim().isNotEmpty) {
            final parent = Directory(savePath.trim()).parent.path;
            return Directory('$parent${sep}media_cache');
          }
        }
      } catch (_) {}

      final home = env['HOME']?.trim();
      if (home != null && home.isNotEmpty) {
        return Directory('$home${sep}media_cache');
      }
    }

    return Directory(
      '${Directory.systemTemp.path}${sep}stammvm_media_cache',
    );
  }

  Directory? get _cacheRoot => _overrideCacheRoot ?? resolveWritableCacheRoot();

  /// Returns `true` while an artwork fetch is actively in progress for [gameId].
  bool isFetching(String gameId) =>
      _inFlightGameIds.contains(gameId.toLowerCase());

  /// Reads `<cacheRoot>/<gameId>/sgdb_meta.json`, or returns `null` if absent.
  SgdbCachedMeta? readMeta(String gameId) {
    final root = _cacheRoot;
    if (root == null) return null;

    final file = File(
      '${root.path}${Platform.pathSeparator}${gameId.toLowerCase()}${Platform.pathSeparator}sgdb_meta.json',
    );
    if (!file.existsSync()) return null;

    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map<String, dynamic>) {
        return SgdbCachedMeta.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  /// Fetches and caches the top-scored hero, logo, and cover/grid for [game].
  ///
  /// Returns `true` when new artwork files were written to disk, or `false` if
  /// skipped (already cached, in-flight, missing API key, or no match found).
  Future<bool> fetchAndCacheArtwork({
    required Game game,
    required String apiKey,
    bool forceRefresh = false,
    int? pinnedSgdbGameId,
  }) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) return false;

    final root = _cacheRoot;
    if (root == null) return false;

    final key = game.id.toLowerCase();
    if (_inFlightGameIds.contains(key)) return false;

    final gameDir = Directory('${root.path}${Platform.pathSeparator}$key');
    if (!forceRefresh &&
        _hasAssetWithStem(gameDir, 'hero') &&
        _hasAssetWithStem(gameDir, 'cover')) {
      return false;
    }

    _inFlightGameIds.add(key);
    final service = SteamGridDBService(
      apiKey: trimmedKey,
      client: _httpClient,
      knownGameIds: _knownGameIds,
    );

    try {
      final bundle = await service.fetchBundleForGame(
        game,
        pinnedSgdbGameId: pinnedSgdbGameId,
      );
      if (bundle == null) return false;

      final heroAsset = bundle.heroes.isNotEmpty ? bundle.heroes.first : null;
      final logoAsset = bundle.logos.isNotEmpty ? bundle.logos.first : null;
      final gridAsset = bundle.grids.isNotEmpty ? bundle.grids.first : null;

      final downloads = await Future.wait<Uint8List?>([
        if (heroAsset != null)
          service.downloadImageBytes(heroAsset.url)
        else
          Future<Uint8List?>.value(null),
        if (logoAsset != null)
          service.downloadImageBytes(logoAsset.url)
        else
          Future<Uint8List?>.value(null),
        if (gridAsset != null)
          service.downloadImageBytes(gridAsset.url)
        else
          Future<Uint8List?>.value(null),
      ]);

      final heroBytes = downloads[0];
      final logoBytes = downloads[1];
      final gridBytes = downloads[2];

      final selectedIds = <String, int>{};
      var wroteAny = false;

      if (heroAsset != null && heroBytes != null && heroBytes.isNotEmpty) {
        await _writeAssetAtomically(
          gameDir: gameDir,
          stem: 'hero',
          extension: heroAsset.fileExtension,
          bytes: heroBytes,
        );
        selectedIds[SgdbAssetType.hero.name] = heroAsset.id;
        wroteAny = true;
      }

      if (logoAsset != null && logoBytes != null && logoBytes.isNotEmpty) {
        await _writeAssetAtomically(
          gameDir: gameDir,
          stem: 'logo',
          extension: logoAsset.fileExtension,
          bytes: logoBytes,
        );
        selectedIds[SgdbAssetType.logo.name] = logoAsset.id;
        wroteAny = true;
      }

      if (gridAsset != null && gridBytes != null && gridBytes.isNotEmpty) {
        await _writeAssetAtomically(
          gameDir: gameDir,
          stem: 'cover',
          extension: gridAsset.fileExtension,
          bytes: gridBytes,
        );
        selectedIds[SgdbAssetType.grid.name] = gridAsset.id;
        wroteAny = true;
      }

      if (wroteAny) {
        final meta = SgdbCachedMeta(
          sgdbGameId: bundle.game.id,
          sgdbName: bundle.game.name,
          fetchedAt: DateTime.now().toUtc(),
          selectedAssetIds: selectedIds,
        );
        await _writeMetaAtomically(gameDir, meta);
      }

      return wroteAny;
    } finally {
      _inFlightGameIds.remove(key);
      service.dispose();
    }
  }

  /// Downloads and pins a specific user-chosen [asset] for [gameId], updating
  /// `sgdb_meta.json` while preserving other selected asset IDs.
  Future<bool> saveSelectedAsset({
    required String gameId,
    required SgdbGame sgdbGame,
    required SgdbAssetType type,
    required SgdbAsset asset,
    required String apiKey,
  }) async {
    final root = _cacheRoot;
    if (root == null) return false;

    final service = SteamGridDBService(
      apiKey: apiKey.trim(),
      client: _httpClient,
      knownGameIds: _knownGameIds,
    );

    try {
      final bytes = await service.downloadImageBytes(asset.url);
      if (bytes == null || bytes.isEmpty) return false;

      final key = gameId.toLowerCase();
      final gameDir = Directory('${root.path}${Platform.pathSeparator}$key');

      await _writeAssetAtomically(
        gameDir: gameDir,
        stem: type.cacheFileStem,
        extension: asset.fileExtension,
        bytes: bytes,
      );

      final existingMeta = readMeta(gameId);
      final updatedSelected = <String, int>{
        ...?existingMeta?.selectedAssetIds,
        type.name: asset.id,
      };
      final meta = SgdbCachedMeta(
        sgdbGameId: sgdbGame.id,
        sgdbName: sgdbGame.name,
        fetchedAt: DateTime.now().toUtc(),
        selectedAssetIds: updatedSelected,
      );
      await _writeMetaAtomically(gameDir, meta);
      return true;
    } finally {
      service.dispose();
    }
  }

  /// Removes all cached artwork and metadata for [gameId].
  Future<void> clearCacheForGame(String gameId) async {
    final root = _cacheRoot;
    if (root == null) return;

    final gameDir = Directory(
      '${root.path}${Platform.pathSeparator}${gameId.toLowerCase()}',
    );
    if (!gameDir.existsSync()) return;

    try {
      for (final entity in gameDir.listSync()) {
        if (entity is File) {
          _evictImageFile(entity);
        }
      }
      await gameDir.delete(recursive: true);
    } catch (_) {}
  }

  /// Removes the entire local artwork cache directory.
  Future<void> clearAllCache() async {
    final root = _cacheRoot;
    if (root == null || !root.existsSync()) return;

    try {
      for (final entity in root.listSync(recursive: true)) {
        if (entity is File) {
          _evictImageFile(entity);
        }
      }
      await root.delete(recursive: true);
    } catch (_) {}
  }

  static bool _hasAssetWithStem(Directory gameDir, String stem) {
    if (!gameDir.existsSync()) return false;
    final sep = Platform.pathSeparator;
    for (final ext in _imageExtensions) {
      if (File('${gameDir.path}$sep$stem.$ext').existsSync()) {
        return true;
      }
    }
    return false;
  }

  static Future<void> _writeAssetAtomically({
    required Directory gameDir,
    required String stem,
    required String extension,
    required Uint8List bytes,
  }) async {
    if (!gameDir.existsSync()) {
      await gameDir.create(recursive: true);
    }

    final sep = Platform.pathSeparator;
    final targetPath = '${gameDir.path}$sep$stem.$extension';
    final tmpFile = File('$targetPath.tmp');
    final targetFile = File(targetPath);

    await tmpFile.writeAsBytes(bytes, flush: true);
    if (targetFile.existsSync()) {
      await targetFile.delete();
    }
    await tmpFile.rename(targetPath);

    // Clean up stale alternate extensions for the same stem (e.g. old hero.jpg).
    for (final ext in _imageExtensions) {
      if (ext == extension) continue;
      final stale = File('${gameDir.path}$sep$stem.$ext');
      if (stale.existsSync()) {
        _evictImageFile(stale);
        try {
          await stale.delete();
        } catch (_) {}
      }
    }

    _evictImageFile(targetFile);
  }

  static Future<void> _writeMetaAtomically(
    Directory gameDir,
    SgdbCachedMeta meta,
  ) async {
    if (!gameDir.existsSync()) {
      await gameDir.create(recursive: true);
    }
    final sep = Platform.pathSeparator;
    final targetPath = '${gameDir.path}${sep}sgdb_meta.json';
    final tmpFile = File('$targetPath.tmp');
    final targetFile = File(targetPath);

    const encoder = JsonEncoder.withIndent('  ');
    await tmpFile.writeAsString(encoder.convert(meta.toJson()), flush: true);
    if (targetFile.existsSync()) {
      await targetFile.delete();
    }
    await tmpFile.rename(targetPath);
  }

  static void _evictImageFile(File file) {
    try {
      FileImage(file).evict().ignore();
    } catch (_) {
      // Headless unit tests may not have PaintingBinding initialized.
    }
  }
}
