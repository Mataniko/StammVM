import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../models/game.dart';
import '../theme/app_theme.dart';
import '../view_models/scanner_view_model.dart';
import '../widgets/adaptive_scaffold.dart';

class ScannerView extends StatefulWidget {
  final ValueChanged<List<Game>> onImportGames;
  final VoidCallback? onCancel;
  final ScannerViewModel? viewModel;
  final Future<String?> Function()? onPickDirectory;

  const ScannerView({
    super.key,
    required this.onImportGames,
    this.onCancel,
    this.viewModel,
    this.onPickDirectory,
  });

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> {
  static const MethodChannel _platformChannel =
      MethodChannel('com.stammvm.stammvm_mobile/platform');
  static const Color _cardBg = Color(0xFF181715);
  static const Color _cardBorder = Color(0xFF2E2C29);
  static const Color _inputFill = Color(0xFF1F1E1C);
  static const Color _brassHeader = Color(0xFFD8C39A);
  static const Color _primaryInk = Color(0xFFFAF8F4);
  static const Color _mutedInk = Color(0xFF9A958C);

  late final TextEditingController _pathController;
  late final ScannerViewModel _viewModel;
  bool _createdOwnViewModel = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = ScannerViewModel(
        gameRepository: GameRepository(),
        settingsRepository: SettingsRepository(),
      );
      _createdOwnViewModel = true;
    }
    _pathController = TextEditingController(text: _viewModel.targetPath);
    if (_pathController.text.isEmpty &&
        (Platform.isAndroid || Platform.isIOS)) {
      _loadDefaultMobileGamesDir();
    }
  }

  Future<void> _loadDefaultMobileGamesDir() async {
    try {
      final defaultDir = await _platformChannel
          .invokeMethod<String>('getDefaultGamesDirectory');
      if (!mounted || defaultDir == null || defaultDir.trim().isEmpty) return;
      if (_pathController.text.isEmpty) {
        final clean = defaultDir.trim();
        setState(() {
          _pathController.text = clean;
        });
        _viewModel.setTargetPath(clean);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pathController.dispose();
    if (_createdOwnViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _browseDirectory() async {
    String? picked;
    if (widget.onPickDirectory != null) {
      picked = await widget.onPickDirectory!();
    } else {
      try {
        if (Platform.isWindows) {
          final result = await Process.run('powershell', [
            '-NoProfile',
            '-Sta',
            '-Command',
            r"Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.FolderBrowserDialog; $f.Description = 'Select Game Folder'; if ($f.ShowDialog() -eq 'OK') { Write-Output $f.SelectedPath }",
          ]);
          if (result.exitCode == 0) {
            picked = result.stdout.toString().trim();
          }
        } else if (Platform.isMacOS) {
          final result = await Process.run('osascript', [
            '-e',
            'POSIX path of (choose folder with prompt "Select Game Folder")',
          ]);
          if (result.exitCode == 0) {
            picked = result.stdout.toString().trim();
          }
        } else if (Platform.isLinux) {
          final result = await Process.run('zenity', [
            '--file-selection',
            '--directory',
            '--title=Select Game Folder',
          ]);
          if (result.exitCode == 0) {
            picked = result.stdout.toString().trim();
          }
        } else if (Platform.isAndroid || Platform.isIOS) {
          picked = await _platformChannel.invokeMethod<String>('pickDirectory');
        }
      } catch (_) {
        // Fallback silently if native picker process is unavailable
      }
    }

    if (!mounted) return;
    if (picked != null && picked.trim().isNotEmpty) {
      final cleanPath = picked.trim();
      setState(() {
        _pathController.text = cleanPath;
      });
      _viewModel.setTargetPath(cleanPath);
    }
  }

  void _runScan() {
    _viewModel.setTargetPath(_pathController.text);
    _viewModel.startScan();
  }

  void _importSelected() {
    final imported = _viewModel.importSelected(
      persistToRepository: !_createdOwnViewModel,
    );
    if (imported.isNotEmpty) {
      widget.onImportGames(imported);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isScanning = _viewModel.isScanning;
        final candidates = _viewModel.discoveredCandidates;
        final selectedIds = _viewModel.selectedGameIds;
        final status = _viewModel.statusMessage;

        return Material(
          color: const Color(0xFF141312),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                children: [
                  if (widget.onCancel != null) ...[
                    Semantics(
                      button: true,
                      label: 'Back to Library',
                      child: IconButton(
                        tooltip: 'Back to Library',
                        icon: const Icon(
                          Icons.arrow_back,
                          color: _primaryInk,
                        ),
                        onPressed: widget.onCancel,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Expanded(
                    child: Text(
                      'Mass Storage Game Scanner',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _primaryInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Scan Directory Input Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TARGET DIRECTORY PATH',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _brassHeader,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 520;
                        final textField = TextField(
                          controller: _pathController,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _primaryInk,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'e.g. C:\\Games or /storage/emulated/0/Games',
                            hintStyle: const TextStyle(
                              color: _mutedInk,
                              fontSize: 13,
                            ),
                            filled: true,
                            fillColor: _inputFill,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: _cardBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: _cardBorder),
                            ),
                          ),
                          onSubmitted: (_) => _runScan(),
                        );
                        final browseButton = AdaptiveButton(
                          key: const ValueKey('scanner_browse_folder_btn'),
                          label: 'Browse…',
                          icon: Icons.folder_open_rounded,
                          backgroundColor: const Color(0xFF282624),
                          onPressed: isScanning ? null : _browseDirectory,
                        );
                        final scanButton = AdaptiveButton(
                          label: isScanning ? 'Scanning...' : 'Scan Directory',
                          icon: isScanning ? null : Icons.search_rounded,
                          onPressed: isScanning ? null : _runScan,
                        );
                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              textField,
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(child: browseButton),
                                  const SizedBox(width: 8),
                                  Expanded(child: scanButton),
                                ],
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: textField),
                            const SizedBox(width: 8),
                            browseButton,
                            const SizedBox(width: 8),
                            scanButton,
                          ],
                        );
                      },
                    ),
                    if (status.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          color: candidates.isEmpty ? _mutedInk : _brassHeader,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Discovered Candidates List
              if (candidates.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Found Candidates (${candidates.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: _primaryInk,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _viewModel.toggleSelectAll,
                      child: Text(
                        selectedIds.length == candidates.length
                            ? 'Deselect All'
                            : 'Select All',
                        style: const TextStyle(color: _brassHeader),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...candidates.map((game) {
                  final isSelected = selectedIds.contains(game.id);
                  final accent = AppTheme.getEngineAccent(game.engineId);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: _cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: _cardBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: CheckboxListTile(
                        value: isSelected,
                        activeColor: AppTheme.primaryAmber,
                        onChanged: (_) => _viewModel.toggleCandidate(game.id),
                        secondary: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: accent),
                          ),
                          child: Text(
                            game.engineId.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: accent,
                            ),
                          ),
                        ),
                        title: Text(
                          game.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _primaryInk,
                          ),
                        ),
                        subtitle: Text(
                          game.path,
                          style: const TextStyle(
                            fontSize: 11,
                            color: _mutedInk,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                AdaptiveButton(
                  label:
                      'Import ${selectedIds.length} Selected Game(s) to Library',
                  icon: Icons.download_done_rounded,
                  onPressed: selectedIds.isEmpty ? null : _importSelected,
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48.0),
                  child: Center(
                    child: Text(
                      'Enter a folder path and click Scan to discover installed games.',
                      style: TextStyle(color: _mutedInk, fontSize: 13),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
