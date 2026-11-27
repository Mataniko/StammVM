import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../models/game.dart';
import '../../models/steamgriddb_models.dart';

/// Client for the SteamGridDB API v2 (`https://www.steamgriddb.com/api/v2`).
class SteamGridDBService {
  static const String baseUrl = 'https://www.steamgriddb.com/api/v2';

  static final RegExp _parentheticalPattern = RegExp(r'\s*\([^)]*\)');
  static final RegExp _trailingEditionPattern = RegExp(
    r'(?:\s*[-–:]?\s*(?:demo|version\s+[\w.]+|floppy|talkie))+\s*$',
    caseSensitive: false,
  );
  static final RegExp _punctuationPattern = RegExp(r"[:\-'’!.,]");
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  static const List<String> _remasterPhrases = [
    'remastered',
    'special edition',
    'definitive',
    'anniversary',
  ];

  final String _apiKey;
  final http.Client _client;
  final bool _ownsClient;
  final Map<String, int> _knownGameIds;
  final Duration _timeout;

  int? _lastStatusCode;
  String? _lastError;

  SteamGridDBService({
    required String apiKey,
    http.Client? client,
    Map<String, int> knownGameIds = const {},
    Duration timeout = const Duration(seconds: 15),
  })  : _apiKey = apiKey.trim(),
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        _knownGameIds = {
          for (final entry in knownGameIds.entries)
            entry.key.toLowerCase(): entry.value,
        },
        _timeout = timeout;

  /// HTTP status code from the most recent API call, if any.
  int? get lastStatusCode => _lastStatusCode;

  /// Human-readable error message from the most recent failed API call, if any.
  String? get lastError => _lastError;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_apiKey',
        'Accept': 'application/json',
      };

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Validates the configured API key against `/search/autocomplete/doom`.
  Future<({bool valid, String? error})> validateApiKey() async {
    if (_apiKey.isEmpty) {
      _lastStatusCode = null;
      _lastError = 'API key is empty.';
      return (valid: false, error: _lastError);
    }

    final uri = Uri.parse('$baseUrl/search/autocomplete/doom');
    try {
      final response =
          await _client.get(uri, headers: _headers).timeout(_timeout);
      _lastStatusCode = response.statusCode;

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          _lastError = null;
          return (valid: true, error: null);
        }
        _lastError = 'Unexpected response from SteamGridDB.';
        return (valid: false, error: _lastError);
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        _lastError =
            'Invalid SteamGridDB API key (HTTP ${response.statusCode}).';
        return (valid: false, error: _lastError);
      }

      if (response.statusCode == 429) {
        _lastError =
            'SteamGridDB rate limit exceeded (HTTP 429). Try again shortly.';
        return (valid: false, error: _lastError);
      }

      _lastError = 'SteamGridDB returned HTTP ${response.statusCode}.';
      return (valid: false, error: _lastError);
    } on TimeoutException {
      _lastStatusCode = null;
      _lastError = 'Request to SteamGridDB timed out.';
      return (valid: false, error: _lastError);
    } catch (e) {
      _lastStatusCode = null;
      _lastError = 'Network error contacting SteamGridDB: $e';
      return (valid: false, error: _lastError);
    }
  }

  /// Searches SteamGridDB games by autocomplete query.
  Future<List<SgdbGame>> searchGames(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.parse(
      '$baseUrl/search/autocomplete/${Uri.encodeComponent(trimmed)}',
    );
    final data = await _getJsonList(uri);
    return data
        .whereType<Map<String, dynamic>>()
        .map(SgdbGame.fromJson)
        .where((g) => g.id > 0)
        .toList();
  }

  /// Fetches static, SFW, non-humor hero banners for [sgdbGameId].
  Future<List<SgdbAsset>> getHeroes(int sgdbGameId) async {
    final uri = Uri.parse(
      '$baseUrl/heroes/game/$sgdbGameId?types=static&nsfw=false&humor=false',
    );
    return _fetchAssets(uri);
  }

  /// Fetches static, SFW, non-humor transparent logos for [sgdbGameId].
  Future<List<SgdbAsset>> getLogos(int sgdbGameId) async {
    final uri = Uri.parse(
      '$baseUrl/logos/game/$sgdbGameId?types=static&nsfw=false&humor=false',
    );
    return _fetchAssets(uri);
  }

  /// Fetches static, SFW, non-humor vertical grids (`600x900`) for [sgdbGameId],
  /// falling back to any static dimensions if none match `600x900`.
  Future<List<SgdbAsset>> getGrids(int sgdbGameId) async {
    final preferredUri = Uri.parse(
      '$baseUrl/grids/game/$sgdbGameId?dimensions=600x900&types=static&nsfw=false&humor=false',
    );
    final preferred = await _fetchAssets(preferredUri);
    if (preferred.isNotEmpty) return preferred;

    // Do not issue a fallback request when authentication or rate limiting failed.
    if (_lastStatusCode == 401 ||
        _lastStatusCode == 403 ||
        _lastStatusCode == 429) {
      return const [];
    }

    final fallbackUri = Uri.parse(
      '$baseUrl/grids/game/$sgdbGameId?types=static&nsfw=false&humor=false',
    );
    return _fetchAssets(fallbackUri);
  }

  /// 3-tier deterministic matcher for a ScummVM [Game] to its SteamGridDB entry.
  Future<SgdbGame?> findBestMatch(Game game) async {
    // Tier 1: Explicit curated ID map override.
    final lowerId = game.id.toLowerCase();
    final knownId = _knownGameIds[lowerId];
    if (knownId != null) {
      return SgdbGame(
        id: knownId,
        name: game.cleanTitle,
        types: const [],
        verified: true,
      );
    }

    // Tier 2: Cleaned title query with colon-prefix fallback.
    final primaryQuery = cleanSearchQuery(game.cleanTitle);
    if (primaryQuery.isEmpty) return null;

    var activeQuery = primaryQuery;
    var candidates = await searchGames(primaryQuery);
    if (candidates.isEmpty && primaryQuery.contains(':')) {
      final beforeColon =
          primaryQuery.substring(0, primaryQuery.indexOf(':')).trim();
      if (beforeColon.isNotEmpty) {
        activeQuery = beforeColon;
        candidates = await searchGames(beforeColon);
      }
    }

    if (candidates.isEmpty) return null;

    // Tier 3: Deterministic candidate scoring (minimum threshold >= 40).
    SgdbGame? bestGame;
    int bestScore = -1000000;
    for (final candidate in candidates) {
      final score = scoreCandidate(activeQuery, candidate);
      if (score > bestScore) {
        bestScore = score;
        bestGame = candidate;
      }
    }

    if (bestGame == null || bestScore < 40) {
      return null;
    }
    return bestGame;
  }

  /// Resolves a [Game] (or uses [pinnedSgdbGameId]) and fetches its heroes,
  /// logos, and grids in parallel, each sorted by `score` descending.
  Future<SgdbGameArtworkBundle?> fetchBundleForGame(
    Game game, {
    int? pinnedSgdbGameId,
  }) async {
    final SgdbGame? matchedGame = pinnedSgdbGameId != null
        ? SgdbGame(
            id: pinnedSgdbGameId,
            name: game.cleanTitle,
            types: const [],
            verified: true,
          )
        : await findBestMatch(game);

    if (matchedGame == null) return null;

    final results = await Future.wait<List<SgdbAsset>>([
      getHeroes(matchedGame.id),
      getLogos(matchedGame.id),
      getGrids(matchedGame.id),
    ]);

    List<SgdbAsset> sortByScoreDesc(List<SgdbAsset> assets) {
      final copy = List<SgdbAsset>.of(assets);
      copy.sort((a, b) => b.score.compareTo(a.score));
      return copy;
    }

    return SgdbGameArtworkBundle(
      game: matchedGame,
      heroes: sortByScoreDesc(results[0]),
      logos: sortByScoreDesc(results[1]),
      grids: sortByScoreDesc(results[2]),
    );
  }

  /// Downloads raw image bytes from [url], returning `null` on failure or timeout.
  Future<Uint8List?> downloadImageBytes(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return response.bodyBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Strips parenthetical metadata and trailing edition markers (`Demo`,
  /// `Version X`, `Floppy`, `Talkie`) from a ScummVM title.
  static String cleanSearchQuery(String rawTitle) {
    var cleaned = rawTitle.replaceAll(_parentheticalPattern, ' ').trim();
    cleaned = cleaned.replaceFirst(_trailingEditionPattern, '').trim();
    cleaned = cleaned.replaceAll(_whitespacePattern, ' ').trim();
    return cleaned;
  }

  /// Normalizes a title for token comparison: lowercase, `&` -> `and`, strips
  /// `:`, `-`, `'`, `!`, `.`, `,`, and collapses whitespace.
  static String normalizeTitle(String title) {
    final lower = title.toLowerCase().replaceAll('&', ' and ');
    final stripped = lower.replaceAll(_punctuationPattern, ' ');
    return stripped.replaceAll(_whitespacePattern, ' ').trim();
  }

  /// Deterministic relevance score for [candidate] against [query].
  static int scoreCandidate(String query, SgdbGame candidate) {
    final normQuery = normalizeTitle(query);
    final normCandidate = normalizeTitle(candidate.name);
    if (normQuery.isEmpty || normCandidate.isEmpty) return 0;

    final queryTokens = normQuery.split(' ').where((t) => t.isNotEmpty).toList();
    final candTokens =
        normCandidate.split(' ').where((t) => t.isNotEmpty).toList();
    final candTokenSet = candTokens.toSet();
    final queryTokenSet = queryTokens.toSet();

    var score = 0;

    if (normCandidate == normQuery) {
      score += 100;
    }

    if (queryTokens.isNotEmpty &&
        queryTokens.every((token) => candTokenSet.contains(token))) {
      score += 45;
    }

    if (candidate.verified) {
      score += 25;
    }

    final candidateHasRemaster = _containsRemasterMarker(
      normCandidate,
      candTokenSet,
    );
    final queryHasRemaster = _containsRemasterMarker(
      normQuery,
      queryTokenSet,
    );
    if (candidateHasRemaster && !queryHasRemaster) {
      score -= 15;
    }

    final extraWords = math.max(0, candTokens.length - queryTokens.length);
    score -= extraWords * 4;

    final releaseYear = _extractReleaseYear(candidate.releaseDate);
    if (releaseYear != null && releaseYear >= 1978 && releaseYear <= 2006) {
      score += 6;
    }

    return score;
  }

  static bool _containsRemasterMarker(
    String normalizedText,
    Set<String> tokens,
  ) {
    if (tokens.contains('hd')) return true;
    for (final phrase in _remasterPhrases) {
      if (normalizedText.contains(phrase)) return true;
    }
    return false;
  }

  static int? _extractReleaseYear(int? releaseDate) {
    if (releaseDate == null || releaseDate <= 0) return null;
    if (releaseDate >= 1900 && releaseDate <= 2100) {
      return releaseDate;
    }
    try {
      return DateTime.fromMillisecondsSinceEpoch(
        releaseDate * 1000,
        isUtc: true,
      ).year;
    } catch (_) {
      return null;
    }
  }

  Future<List<SgdbAsset>> _fetchAssets(Uri uri) async {
    final data = await _getJsonList(uri);
    return data
        .whereType<Map<String, dynamic>>()
        .map(SgdbAsset.fromJson)
        .where((a) => a.url.isNotEmpty)
        .toList();
  }

  Future<List<dynamic>> _getJsonList(Uri uri) async {
    if (_apiKey.isEmpty) {
      _lastStatusCode = null;
      _lastError = 'API key is empty.';
      return const [];
    }

    try {
      final response =
          await _client.get(uri, headers: _headers).timeout(_timeout);
      _lastStatusCode = response.statusCode;

      if (response.statusCode == 401 || response.statusCode == 403) {
        _lastError = 'Unauthorized (HTTP ${response.statusCode}).';
        return const [];
      }
      if (response.statusCode == 404) {
        _lastError = 'Not found (HTTP 404).';
        return const [];
      }
      if (response.statusCode == 429) {
        _lastError = 'Rate limited (HTTP 429).';
        return const [];
      }
      if (response.statusCode != 200) {
        _lastError = 'HTTP ${response.statusCode}';
        return const [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded['success'] == true &&
          decoded['data'] is List) {
        _lastError = null;
        return decoded['data'] as List<dynamic>;
      }

      _lastError = 'Malformed SteamGridDB response.';
      return const [];
    } on TimeoutException {
      _lastStatusCode = null;
      _lastError = 'Request timed out.';
      return const [];
    } catch (e) {
      _lastStatusCode = null;
      _lastError = e.toString();
      return const [];
    }
  }
}
