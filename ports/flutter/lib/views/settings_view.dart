import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/binary_resolver_service.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';
import '../view_models/settings_view_model.dart';
import '../widgets/adaptive_scaffold.dart';
import '../app/stammvm_app.dart';

class SettingsView extends StatefulWidget {
  final AppSettings? settings;
  final ValueChanged<AppSettings>? onSettingsChanged;
  final VoidCallback? onBack;
  final SettingsViewModel? viewModel;

  const SettingsView({
    super.key,
    this.settings,
    this.onSettingsChanged,
    this.onBack,
    this.viewModel,
  });

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  static const Color _cardBg = Color(0xFF181715);
  static const Color _cardBorder = Color(0xFF2E2C29);
  static const Color _inputFill = Color(0xFF1F1E1C);
  static const Color _brassHeader = Color(0xFFD8C39A);
  static const Color _primaryInk = Color(0xFFFAF8F4);
  static const Color _mutedInk = Color(0xFF9A958C);

  late final SettingsViewModel _viewModel;
  bool _createdOwnViewModel = false;
  late final TextEditingController _exeController;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = SettingsViewModel(
        settingsRepository: SettingsRepository(initialSettings: widget.settings),
      );
      _createdOwnViewModel = true;
    }
    _exeController = TextEditingController(text: _viewModel.settings.executablePath);
  }

  @override
  void dispose() {
    _exeController.dispose();
    if (_createdOwnViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _notifyChange() {
    widget.onSettingsChanged?.call(_viewModel.settings);
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: _brassHeader),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _brassHeader,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Material(
      color: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final isCupertino = AppTheme.isCupertino(context, uiStyle);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final settings = _viewModel.settings;
        final detectedExe = BinaryResolverService.findExecutable(customPath: settings.executablePath);

        return Material(
          color: const Color(0xFF141312),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
            children: [
              if (widget.onBack != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    label: 'Back to Library',
                    child: IconButton(
                      tooltip: 'Back to Library',
                      icon: const Icon(
                        Icons.arrow_back,
                        color: _primaryInk,
                      ),
                      onPressed: widget.onBack,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const Text(
                'StammVM Engine Settings',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _primaryInk),
              ),
              const SizedBox(height: 4),
              const Text(
                'Configure native virtual machine parameters, graphics shaders, and audio drivers.',
                style: TextStyle(fontSize: 12, color: _mutedInk),
              ),

              // 1. Native Executable
              _buildSectionHeader(
                'NATIVE ENGINE RUNTIME',
                isCupertino ? CupertinoIcons.gear_alt_fill : Icons.build_rounded,
              ),
              _buildCard([
                Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            detectedExe != null ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                            color: detectedExe != null ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              detectedExe != null ? 'Runtime Executable Found' : 'Executable Path Customization',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: detectedExe != null ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (detectedExe != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          detectedExe,
                          style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: _mutedInk),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _exeController,
                        style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: _primaryInk),
                        decoration: InputDecoration(
                          hintText: 'Custom StammVM.exe or stammvm path...',
                          hintStyle: const TextStyle(color: _mutedInk, fontSize: 12),
                          filled: true,
                          fillColor: _inputFill,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: _cardBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: _cardBorder),
                          ),
                        ),
                        onChanged: (val) {
                          _viewModel.updateSettings(settings.copyWith(executablePath: val));
                          _notifyChange();
                        },
                      ),
                    ],
                  ),
                ),
              ]),

              // 2. Graphics & Emulation
              _buildSectionHeader(
                'GRAPHICS & HARDWARE RENDERING',
                isCupertino ? CupertinoIcons.tv : Icons.tv_rounded,
              ),
              _buildCard([
                SwitchListTile.adaptive(
                  value: settings.fullscreen,
                  activeTrackColor: AppTheme.primaryAmber,
                  title: const Text(
                    'Fullscreen Mode',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _primaryInk,
                    ),
                  ),
                  subtitle: const Text('Pass -f to StammVM native process', style: TextStyle(fontSize: 11, color: _mutedInk)),
                  onChanged: (v) {
                    _viewModel.updateSettings(settings.copyWith(fullscreen: v));
                    _notifyChange();
                  },
                ),
                const Divider(height: 1, color: _cardBorder),
                SwitchListTile.adaptive(
                  value: settings.aspectRatio,
                  activeTrackColor: AppTheme.primaryAmber,
                  title: const Text(
                    'Aspect Ratio Correction',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _primaryInk,
                    ),
                  ),
                  subtitle: const Text('Force authentic 4:3 CRT geometry (--aspect-ratio)', style: TextStyle(fontSize: 11, color: _mutedInk)),
                  onChanged: (v) {
                    _viewModel.updateSettings(settings.copyWith(aspectRatio: v));
                    _notifyChange();
                  },
                ),
                const Divider(height: 1, color: _cardBorder),
                SwitchListTile.adaptive(
                  value: settings.filtering,
                  activeTrackColor: AppTheme.primaryAmber,
                  title: const Text(
                    'Bilinear Texture Filtering',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _primaryInk,
                    ),
                  ),
                  subtitle: const Text('Smooth pixel edges vs razor-sharp integer pixels', style: TextStyle(fontSize: 11, color: _mutedInk)),
                  onChanged: (v) {
                    _viewModel.updateSettings(settings.copyWith(filtering: v));
                    _notifyChange();
                  },
                ),
              ]),

              // 3. Audio Mixer
              _buildSectionHeader(
                'AUDIO SYNTHESIZER & VOLUMES',
                isCupertino ? CupertinoIcons.speaker_2_fill : Icons.volume_up_rounded,
              ),
              _buildCard([
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Music Volume',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _primaryInk,
                              ),
                            ),
                          ),
                          Text(
                            '${(settings.musicVolume / 255 * 100).round()}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _primaryInk,
                            ),
                          ),
                        ],
                      ),
                      AdaptiveSlider(
                        value: settings.musicVolume / 255.0,
                        onChanged: (v) {
                          _viewModel.updateSettings(settings.copyWith(musicVolume: (v * 255).round()));
                          _notifyChange();
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'SFX Volume',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _primaryInk,
                              ),
                            ),
                          ),
                          Text(
                            '${(settings.sfxVolume / 255 * 100).round()}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _primaryInk,
                            ),
                          ),
                        ],
                      ),
                      AdaptiveSlider(
                        value: settings.sfxVolume / 255.0,
                        onChanged: (v) {
                          _viewModel.updateSettings(settings.copyWith(sfxVolume: (v * 255).round()));
                          _notifyChange();
                        },
                      ),
                    ],
                  ),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}
