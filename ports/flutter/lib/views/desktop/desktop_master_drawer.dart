import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_settings.dart';
import '../../models/game.dart';
import '../../view_models/library_view_model.dart';
import '../widgets/play_triangle_icon.dart';
import '../widgets/stammvm_wordmark.dart';

class DesktopMasterDrawer extends StatefulWidget {
  final List<Game> filteredGames;
  final List<LibraryFilterChip>? filterChips;
  final int? totalGameCount;
  final Game? selectedGame;
  final TextEditingController searchController;
  final GroupByMode groupByMode;
  final String selectedFilter;
  final ValueChanged<String>? onFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<Game> onSelectGame;
  final ValueChanged<Game>? onLaunchGame;
  final bool Function(String)? isGameRunning;
  final ValueChanged<GroupByMode> onGroupByChanged;
  final VoidCallback onOpenAbout;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenScanner;
  final StageColorMode stageColorMode;
  final VoidCallback? onToggleStageColorMode;
  final bool isCompact;

  const DesktopMasterDrawer({
    super.key,
    required this.filteredGames,
    this.filterChips,
    this.totalGameCount,
    this.selectedGame,
    required this.searchController,
    required this.groupByMode,
    this.selectedFilter = 'All',
    this.onFilterChanged,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onSelectGame,
    this.onLaunchGame,
    this.isGameRunning,
    required this.onGroupByChanged,
    required this.onOpenAbout,
    required this.onOpenSettings,
    required this.onOpenScanner,
    this.stageColorMode = StageColorMode.neutralBleed,
    this.onToggleStageColorMode,
    this.isCompact = false,
  });

  @override
  State<DesktopMasterDrawer> createState() => _DesktopMasterDrawerState();
}

class _DesktopMasterDrawerState extends State<DesktopMasterDrawer> {
  final FocusNode _searchFocusNode = FocusNode();
  String? _lastTappedGameId;
  DateTime? _lastTapTime;
  String? _hoveredGameId;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _selectAdjacentGame(int delta) {
    final games = widget.filteredGames;
    if (games.isEmpty) return;
    final currentId = widget.selectedGame?.id;
    final currentIndex =
        currentId == null ? -1 : games.indexWhere((g) => g.id == currentId);
    if (currentIndex == -1) {
      widget.onSelectGame(games.first);
      return;
    }
    final nextIndex = (currentIndex + delta).clamp(0, games.length - 1);
    widget.onSelectGame(games[nextIndex]);
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (!mounted) return false;
    if (event is! KeyDownEvent) return false;

    if (event.logicalKey == LogicalKeyboardKey.keyF &&
        HardwareKeyboard.instance.isControlPressed) {
      _searchFocusNode.requestFocus();
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _selectAdjacentGame(1);
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _selectAdjacentGame(-1);
      return true;
    }
    if ((event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        !_searchFocusNode.hasFocus &&
        widget.selectedGame != null) {
      widget.onLaunchGame?.call(widget.selectedGame!);
      return true;
    }
    return false;
  }

  void _handleRowTap(Game game) {
    widget.onSelectGame(game);
    final now = DateTime.now();
    if (_lastTappedGameId == game.id &&
        _lastTapTime != null &&
        now.difference(_lastTapTime!).inMilliseconds <= 320) {
      _lastTappedGameId = null;
      _lastTapTime = null;
      widget.onLaunchGame?.call(game);
    } else {
      _lastTappedGameId = game.id;
      _lastTapTime = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          _searchFocusNode.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          _selectAdjacentGame(1);
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          _selectAdjacentGame(-1);
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (!_searchFocusNode.hasFocus && widget.selectedGame != null) {
            widget.onLaunchGame?.call(widget.selectedGame!);
          }
        },
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () {
          if (!_searchFocusNode.hasFocus && widget.selectedGame != null) {
            widget.onLaunchGame?.call(widget.selectedGame!);
          }
        },
      },
      child: Focus(
        autofocus: false,
        child: Container(
          color: const Color(0xFF141413),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. StammVM Header Bar
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  widget.isCompact ? 12 : 16,
                  16,
                  widget.isCompact ? 8 : 10,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    label: 'About StammVM',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        key: const ValueKey('desktop_stammvm_logo'),
                        onTap: widget.onOpenAbout,
                        child: StammVMWordmark(
                          fontSize: widget.isCompact ? 18 : 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Search Input (Ctrl+F shortcut active silently)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.isCompact ? 10 : 12,
                  vertical: 4,
                ),
                child: Container(
                  constraints: BoxConstraints(
                    minHeight: widget.isCompact ? 32 : 36,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1B1A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF2B2927)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search,
                        size: 15,
                        color: Color(0xFF9A958C),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Material(
                          type: MaterialType.transparency,
                          child: TextField(
                            controller: widget.searchController,
                            focusNode: _searchFocusNode,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFFAF8F4),
                            ),
                            cursorColor: const Color(0xFFFAF8F4),
                            decoration: InputDecoration(
                              hintText: widget.isCompact
                                  ? 'Search...'
                                  : 'Search games...',
                              hintStyle: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8E8A82),
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            onChanged: widget.onSearchChanged,
                          ),
                        ),
                      ),
                      if (widget.searchController.text.isNotEmpty)
                        Semantics(
                          button: true,
                          label: 'Clear search',
                          child: Tooltip(
                            message: 'Clear search',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: widget.onClearSearch,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Color(0xFF9A958C),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // 3. Scrollable Game List
              Expanded(
                child: widget.filteredGames.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching games',
                          style: TextStyle(
                            color: Color(0xFF9A958C),
                            fontSize: 12,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        itemCount: widget.filteredGames.length,
                        itemBuilder: (context, idx) {
                          final game = widget.filteredGames[idx];
                          final isSelected = widget.selectedGame?.id == game.id;
                          return _buildGameListRow(game, isSelected);
                        },
                      ),
              ),

              // 4. Bottom Action Bar (+ Add Game & Global Settings)
              Container(
                padding: EdgeInsets.all(widget.isCompact ? 8 : 12),
                decoration: const BoxDecoration(
                  color: Color(0xFF111110),
                  border: Border(
                    top: BorderSide(color: Color(0xFF242321), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: '+ Add Game',
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: widget.onOpenScanner,
                            child: Container(
                              constraints: BoxConstraints(
                                minHeight: widget.isCompact ? 34 : 38,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF8F4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  '+ Add Game',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: widget.isCompact ? 12 : 13,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF141312),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: 'Engine Settings',
                      child: Tooltip(
                        message: 'Engine Settings',
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: widget.onOpenSettings,
                            child: Container(
                              width: widget.isCompact ? 34 : 38,
                              height: widget.isCompact ? 34 : 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF201F1D),
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: const Color(0xFF302E2B)),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.settings_outlined,
                                  size: 18,
                                  color: Color(0xFFE5E0D6),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameListRow(Game game, bool isSelected) {
    final thumbPath = game.boxArtPath ?? game.heroImagePath;
    final hasThumb = thumbPath != null && File(thumbPath).existsSync();
    final isRunning =
        widget.isGameRunning != null && widget.isGameRunning!(game.id);
    final isHovered = _hoveredGameId == game.id;

    final double thumbW = widget.isCompact ? 28 : 32;
    final double thumbH = widget.isCompact ? 37 : 42;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: game.cleanTitle,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hoveredGameId = game.id),
          onExit: (_) {
            if (_hoveredGameId == game.id) {
              setState(() => _hoveredGameId = null);
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _handleRowTap(game),
            child: Container(
              constraints:
                  BoxConstraints(minHeight: widget.isCompact ? 44 : 50),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF252321)
                    : (isHovered
                        ? const Color(0xFF1C1B19)
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? const Color(0x28FFFFFF)
                      : (isHovered
                          ? const Color(0x14FFFFFF)
                          : Colors.transparent),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  // Clean 3:4 Cover Thumbnail or Neutral Monogram
                  Container(
                    width: thumbW,
                    height: thumbH,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1D1B),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: const Color(0x22FFFFFF),
                        width: 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: hasThumb
                        ? Image.file(
                            File(thumbPath),
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildMonogramBadge(game),
                          )
                        : _buildMonogramBadge(game),
                  ),
                  const SizedBox(width: 10),
                  // Clean Game Title + optional running dot & favorite star
                  Expanded(
                    child: Row(
                      children: [
                        if (isRunning) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4ADE80),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            game.cleanTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: widget.isCompact ? 12 : 13,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? const Color(0xFFFAF8F4)
                                  : const Color(0xFFEAE6DF),
                            ),
                          ),
                        ),
                        if (game.isFavorite && !widget.isCompact) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Color(0xFFC8BCA4),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if ((isSelected || isHovered) &&
                      !widget.isCompact &&
                      widget.onLaunchGame != null) ...[
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: 'Launch ${game.cleanTitle}',
                      child: Tooltip(
                        message: 'Launch ${game.cleanTitle}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onLaunchGame!(game),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF33302C)
                                  : const Color(0xFF282624),
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: const Color(0x24FFFFFF)),
                            ),
                            child: const Center(
                              child: PlayTriangleIcon(
                                size: 8.5,
                                color: Color(0xFFFAF8F4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonogramBadge(Game game) {
    return ColoredBox(
      color: const Color(0xFF1E1D1B),
      child: Center(
        child: Text(
          game.monogram,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(0xFFEAE6DF),
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}
