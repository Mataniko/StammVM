import 'package:flutter/material.dart';

import '../../../data/services/artwork_cache_service.dart';
import '../../../data/services/steamgriddb_service.dart';
import '../../../models/game.dart';
import '../../../models/steamgriddb_models.dart';

/// Modal dialog allowing users to search SteamGridDB, switch game matches,
/// browse Hero / Logo / Cover candidates, and save a chosen asset locally.
class ArtworkPickerDialog extends StatefulWidget {
  final Game game;
  final String apiKey;
  final VoidCallback onArtworkUpdated;

  /// Optional injectable service for testing.
  final SteamGridDBService? service;

  /// Optional injectable cache service for testing.
  final ArtworkCacheService? cacheService;

  /// Optional override invoked instead of downloading via [ArtworkCacheService]
  /// (primarily for deterministic widget tests).
  final Future<bool> Function(
    SgdbGame sgdbGame,
    SgdbAssetType type,
    SgdbAsset asset,
  )? onSelectAsset;

  const ArtworkPickerDialog({
    super.key,
    required this.game,
    required this.apiKey,
    required this.onArtworkUpdated,
    this.service,
    this.cacheService,
    this.onSelectAsset,
  });

  static Future<void> show(
    BuildContext context, {
    required Game game,
    required String apiKey,
    required VoidCallback onArtworkUpdated,
    SteamGridDBService? service,
    ArtworkCacheService? cacheService,
    Future<bool> Function(
      SgdbGame sgdbGame,
      SgdbAssetType type,
      SgdbAsset asset,
    )? onSelectAsset,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xB809090B),
      builder: (dialogContext) => ArtworkPickerDialog(
        game: game,
        apiKey: apiKey,
        onArtworkUpdated: onArtworkUpdated,
        service: service,
        cacheService: cacheService,
        onSelectAsset: onSelectAsset,
      ),
    );
  }

  @override
  State<ArtworkPickerDialog> createState() => _ArtworkPickerDialogState();
}

class _ArtworkPickerDialogState extends State<ArtworkPickerDialog> {
  static const Color _surfaceBg = Color(0xFF17171B);
  static const Color _headerBg = Color(0xFF131316);
  static const Color _sectionBg = Color(0xFF1F1F24);
  static const Color _borderColor = Color(0xFF2D2D34);
  static const Color _primaryInk = Color(0xFFFAF8F4);
  static const Color _mutedInk = Color(0xFFA09C96);
  static const Color _accentInk = Color(0xFFE5A46B);
  static const Color _savedGreen = Color(0xFF22C55E);

  late final TextEditingController _searchController;
  late final SteamGridDBService _service;
  late final bool _ownsService;
  late final ArtworkCacheService _cacheService;

  SgdbAssetType _activeTab = SgdbAssetType.hero;
  SgdbGame? _matchedGame;
  List<SgdbGame> _searchResults = const [];
  bool _showSearchResults = false;

  List<SgdbAsset> _heroes = const [];
  List<SgdbAsset> _logos = const [];
  List<SgdbAsset> _grids = const [];

  bool _isLoading = false;
  bool _isSearching = false;
  int? _savingAssetId;
  int? _savedAssetId;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.game.cleanTitle);
    _ownsService = widget.service == null;
    _service = widget.service ?? SteamGridDBService(apiKey: widget.apiKey);
    _cacheService = widget.cacheService ?? ArtworkCacheService.instance;
    _loadInitialBundle();
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }

  Future<void> _loadInitialBundle() async {
    if (widget.apiKey.trim().isEmpty && widget.service == null) {
      setState(() {
        _errorMessage = 'Add a SteamGridDB API key in Global Settings first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final cachedMeta = _cacheService.readMeta(widget.game.id);
      final bundle = await _service.fetchBundleForGame(
        widget.game,
        pinnedSgdbGameId: cachedMeta?.sgdbGameId,
      );
      if (!mounted) return;
      if (bundle == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = _service.lastError ??
              'No SteamGridDB match found for "${widget.game.cleanTitle}". Try searching above.';
        });
        return;
      }
      setState(() {
        _matchedGame = bundle.game;
        _heroes = bundle.heroes;
        _logos = bundle.logos;
        _grids = bundle.grids;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load artwork: $e';
      });
    }
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      final results = await _service.searchGames(query);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _showSearchResults = true;
        _isSearching = false;
        if (results.isEmpty) {
          _errorMessage = 'No games found on SteamGridDB for "$query".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _errorMessage = 'Search failed: $e';
      });
    }
  }

  Future<void> _selectSgdbGame(SgdbGame sgdbGame) async {
    setState(() {
      _matchedGame = sgdbGame;
      _showSearchResults = false;
      _isLoading = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final results = await Future.wait<List<SgdbAsset>>([
        _service.getHeroes(sgdbGame.id),
        _service.getLogos(sgdbGame.id),
        _service.getGrids(sgdbGame.id),
      ]);
      if (!mounted) return;
      List<SgdbAsset> sortDesc(List<SgdbAsset> list) {
        final copy = List<SgdbAsset>.of(list);
        copy.sort((a, b) => b.score.compareTo(a.score));
        return copy;
      }

      setState(() {
        _heroes = sortDesc(results[0]);
        _logos = sortDesc(results[1]);
        _grids = sortDesc(results[2]);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to fetch assets for "${sgdbGame.name}": $e';
      });
    }
  }

  Future<void> _handleAssetTap(SgdbAsset asset) async {
    final sgdbGame = _matchedGame ??
        SgdbGame(id: 0, name: widget.game.cleanTitle, verified: false);
    if (_savingAssetId != null) return;

    setState(() {
      _savingAssetId = asset.id;
      _statusMessage = null;
      _errorMessage = null;
    });

    try {
      final bool saved;
      if (widget.onSelectAsset != null) {
        saved = await widget.onSelectAsset!(sgdbGame, _activeTab, asset);
      } else {
        saved = await _cacheService.saveSelectedAsset(
          gameId: widget.game.id,
          sgdbGame: sgdbGame,
          type: _activeTab,
          asset: asset,
          apiKey: widget.apiKey,
        );
      }
      if (!mounted) return;
      if (saved) {
        widget.onArtworkUpdated();
        setState(() {
          _savingAssetId = null;
          _savedAssetId = asset.id;
          _statusMessage = '✓ Saved';
        });
      } else {
        setState(() {
          _savingAssetId = null;
          _errorMessage = 'Could not download selected artwork.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _savingAssetId = null;
        _errorMessage = 'Error saving artwork: $e';
      });
    }
  }

  List<SgdbAsset> get _activeAssets => switch (_activeTab) {
        SgdbAssetType.hero => _heroes,
        SgdbAssetType.logo => _logos,
        SgdbAssetType.grid => _grids,
        SgdbAssetType.icon => const [],
      };

  @override
  Widget build(BuildContext context) {
    final assets = _activeAssets;

    return Dialog(
      key: const ValueKey('artwork_picker_dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
        child: Container(
          decoration: BoxDecoration(
            color: _surfaceBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor, width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                offset: Offset(0, 18),
                blurRadius: 42,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
                decoration: const BoxDecoration(
                  color: _headerBg,
                  border: Border(
                    bottom: BorderSide(color: _borderColor, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose Artwork · ${widget.game.cleanTitle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _primaryInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _matchedGame != null
                                ? 'Matched: ${_matchedGame!.name} (#${_matchedGame!.id})'
                                : 'Search SteamGridDB to select a game match',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: _mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      Container(
                        key: const ValueKey('artwork_picker_saved_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF14532D),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _savedGreen),
                        ),
                        child: Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _primaryInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    IconButton(
                      key: const ValueKey('artwork_picker_close_btn'),
                      tooltip: 'Close',
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: _mutedInk,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('artwork_picker_search_field'),
                        controller: _searchController,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _primaryInk,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search SteamGridDB title...',
                          hintStyle: const TextStyle(
                            fontSize: 12.5,
                            color: _mutedInk,
                          ),
                          filled: true,
                          fillColor: _sectionBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: _borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: _borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: _accentInk),
                          ),
                        ),
                        onSubmitted: (_) => _performSearch(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      key: const ValueKey('artwork_picker_search_btn'),
                      onPressed: _isSearching ? null : _performSearch,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryInk,
                        foregroundColor: const Color(0xFF121215),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isSearching
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Search',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              // Search results picker list (when user searched)
              if (_showSearchResults && _searchResults.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  decoration: BoxDecoration(
                    color: _sectionBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: _borderColor),
                    itemBuilder: (context, index) {
                      final sgdbGame = _searchResults[index];
                      final isSelected = _matchedGame?.id == sgdbGame.id;
                      return ListTile(
                        dense: true,
                        selected: isSelected,
                        title: Text(
                          sgdbGame.name,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? _accentInk : _primaryInk,
                          ),
                        ),
                        trailing: sgdbGame.verified
                            ? const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: _accentInk,
                              )
                            : null,
                        onTap: () => _selectSgdbGame(sgdbGame),
                      );
                    },
                  ),
                ),

              // Tab bar: Hero | Logo | Cover
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildTabPill(
                      key: const ValueKey('artwork_picker_tab_hero'),
                      label: 'Hero (${_heroes.length})',
                      type: SgdbAssetType.hero,
                    ),
                    const SizedBox(width: 8),
                    _buildTabPill(
                      key: const ValueKey('artwork_picker_tab_logo'),
                      label: 'Logo (${_logos.length})',
                      type: SgdbAssetType.logo,
                    ),
                    const SizedBox(width: 8),
                    _buildTabPill(
                      key: const ValueKey('artwork_picker_tab_grid'),
                      label: 'Cover (${_grids.length})',
                      type: SgdbAssetType.grid,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: _borderColor),

              // Error banner if any
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFF87171),
                    ),
                  ),
                ),

              // Asset grid
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: _accentInk),
                      )
                    : assets.isEmpty
                        ? Center(
                            child: Text(
                              'No ${_activeTab.cacheFileStem} artwork available for this match.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: _mutedInk,
                              ),
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final int crossAxisCount;
                              final double aspectRatio;
                              switch (_activeTab) {
                                case SgdbAssetType.hero:
                                  crossAxisCount = width >= 540 ? 2 : 1;
                                  aspectRatio = 2.6;
                                case SgdbAssetType.logo:
                                  crossAxisCount = width >= 540 ? 3 : 2;
                                  aspectRatio = 1.7;
                                case SgdbAssetType.grid:
                                case SgdbAssetType.icon:
                                  crossAxisCount = width >= 540 ? 3 : 2;
                                  aspectRatio = 0.7;
                              }

                              return GridView.builder(
                                padding: const EdgeInsets.all(16),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: aspectRatio,
                                ),
                                itemCount: assets.length,
                                itemBuilder: (context, index) =>
                                    _buildAssetTile(assets[index]),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabPill({
    required Key key,
    required String label,
    required SgdbAssetType type,
  }) {
    final isSelected = _activeTab == type;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: key,
        onTap: () => setState(() => _activeTab = type),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? _primaryInk : _sectionBg,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: isSelected ? _primaryInk : _borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isSelected ? const Color(0xFF121215) : _mutedInk,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssetTile(SgdbAsset asset) {
    final isSaving = _savingAssetId == asset.id;
    final isSaved = _savedAssetId == asset.id;
    final imageUrl = asset.thumb.isNotEmpty ? asset.thumb : asset.url;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: ValueKey('artwork_candidate_${asset.id}'),
        onTap: () => _handleAssetTap(asset),
        child: Container(
          decoration: BoxDecoration(
            color: _sectionBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isSaved ? _savedGreen : _borderColor,
              width: isSaved ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl.isNotEmpty)
                Image.network(
                  imageUrl,
                  fit: _activeTab == SgdbAssetType.logo
                      ? BoxFit.contain
                      : BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: _mutedInk,
                      size: 28,
                    ),
                  ),
                )
              else
                const Center(
                  child: Icon(
                    Icons.image_outlined,
                    color: _mutedInk,
                    size: 28,
                  ),
                ),

              // Bottom metadata strip: score + dimensions
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  color: const Color(0xC8121215),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '★ ${asset.score}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _accentInk,
                        ),
                      ),
                      Text(
                        '${asset.width}×${asset.height}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: _primaryInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (isSaving)
                Container(
                  color: const Color(0x99000000),
                  child: const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: _primaryInk,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
