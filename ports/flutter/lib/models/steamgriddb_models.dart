/// Asset categories supported by the SteamGridDB API v2.
enum SgdbAssetType {
  hero,
  logo,
  grid,
  icon;

  /// Canonical filename stem used inside the local `media_cache/<gameId>/` folder.
  String get cacheFileStem => switch (this) {
        SgdbAssetType.hero => 'hero',
        SgdbAssetType.logo => 'logo',
        SgdbAssetType.grid => 'cover',
        SgdbAssetType.icon => 'icon',
      };
}

/// Game entry returned by SteamGridDB `/search/autocomplete/{term}` or `/games/id/{id}`.
class SgdbGame {
  final int id;
  final String name;
  final List<String> types;
  final bool verified;
  final int? releaseDate;

  const SgdbGame({
    required this.id,
    required this.name,
    this.types = const [],
    this.verified = false,
    this.releaseDate,
  });

  factory SgdbGame.fromJson(Map<String, dynamic> json) {
    return SgdbGame(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      types: (json['types'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      verified: json['verified'] as bool? ?? false,
      releaseDate: (json['release_date'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'types': types,
      'verified': verified,
      if (releaseDate != null) 'release_date': releaseDate,
    };
  }
}

/// Single artwork asset (hero, logo, grid/cover, or icon) returned by SteamGridDB.
class SgdbAsset {
  final int id;
  final int score;
  final String style;
  final int width;
  final int height;
  final bool nsfw;
  final bool humor;
  final String mime;
  final String url;
  final String thumb;

  const SgdbAsset({
    required this.id,
    required this.score,
    required this.style,
    required this.width,
    required this.height,
    required this.nsfw,
    required this.humor,
    required this.mime,
    required this.url,
    required this.thumb,
  });

  factory SgdbAsset.fromJson(Map<String, dynamic> json) {
    return SgdbAsset(
      id: (json['id'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toInt() ?? 0,
      style: json['style'] as String? ?? '',
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      nsfw: json['nsfw'] as bool? ?? false,
      humor: json['humor'] as bool? ?? false,
      mime: json['mime'] as String? ?? '',
      url: json['url'] as String? ?? '',
      thumb: json['thumb'] as String? ?? '',
    );
  }

  /// Resolves the canonical file extension (`png`, `jpg`, `webp`, `ico`) from
  /// [mime], falling back to the [url] path extension or `'png'`.
  String get fileExtension {
    final normalizedMime = mime.trim().toLowerCase();
    switch (normalizedMime) {
      case 'image/png':
        return 'png';
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/webp':
        return 'webp';
      case 'image/x-icon':
      case 'image/vnd.microsoft.icon':
        return 'ico';
    }

    final uri = Uri.tryParse(url);
    final path = (uri?.path ?? url).toLowerCase();
    final dotIdx = path.lastIndexOf('.');
    if (dotIdx != -1 && dotIdx + 1 < path.length) {
      final ext = path.substring(dotIdx + 1);
      switch (ext) {
        case 'png':
          return 'png';
        case 'jpg':
        case 'jpeg':
          return 'jpg';
        case 'webp':
          return 'webp';
        case 'ico':
          return 'ico';
      }
    }
    return 'png';
  }
}

/// Aggregated artwork bundle for a matched SteamGridDB game.
class SgdbGameArtworkBundle {
  final SgdbGame game;
  final List<SgdbAsset> heroes;
  final List<SgdbAsset> logos;
  final List<SgdbAsset> grids;

  const SgdbGameArtworkBundle({
    required this.game,
    this.heroes = const [],
    this.logos = const [],
    this.grids = const [],
  });
}

/// Persisted metadata stored in `<cacheRoot>/<gameId>/sgdb_meta.json`.
class SgdbCachedMeta {
  final int sgdbGameId;
  final String sgdbName;
  final DateTime fetchedAt;
  final Map<String, int> selectedAssetIds;

  const SgdbCachedMeta({
    required this.sgdbGameId,
    required this.sgdbName,
    required this.fetchedAt,
    this.selectedAssetIds = const {},
  });

  Map<String, dynamic> toJson() {
    return {
      'sgdbGameId': sgdbGameId,
      'sgdbName': sgdbName,
      'fetchedAt': fetchedAt.toUtc().toIso8601String(),
      'selectedAssetIds': selectedAssetIds,
    };
  }

  factory SgdbCachedMeta.fromJson(Map<String, dynamic> json) {
    final rawSelected = json['selectedAssetIds'];
    final selected = <String, int>{};
    if (rawSelected is Map) {
      for (final entry in rawSelected.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is num) {
          selected[key] = value.toInt();
        }
      }
    }
    final parsedDate = json['fetchedAt'] is String
        ? DateTime.tryParse(json['fetchedAt'] as String)
        : null;
    return SgdbCachedMeta(
      sgdbGameId: (json['sgdbGameId'] as num?)?.toInt() ?? 0,
      sgdbName: json['sgdbName'] as String? ?? '',
      fetchedAt: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      selectedAssetIds: selected,
    );
  }
}
