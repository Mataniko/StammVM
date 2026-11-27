import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../models/app_settings.dart';
import '../../models/game.dart';

/// "Options" tab inside the in-game pause overlay.
///
/// Focused strictly on live runtime settings that take effect immediately on
/// the active engine session:
/// - `Display Aspect & Filter` (`4:3 PIXEL`, `4:3 CRT`, `STRETCH`)
/// - `Window Mode (F11)` (`WINDOWED`, `FULLSCREEN`) on desktop/landscape
/// - `Dialogue & Subtitles` (unless locked by `GUIO_NOSPEECH`)
/// - `Touch Input Mode` (`DIRECT`, `TRACKPAD`) on mobile/compact viewports
/// - Live `Music` and `Sound Effects & Speech` volume sliders + `Mute Audio`
class InGameOptionsTab extends StatelessWidget {
  final Game game;
  final AppSettings settings;
  final String effectiveVideoFilter;
  final bool isFullscreen;
  final bool isTrackpadMode;
  final void Function(String field, String value) onSelectGameOption;
  final ValueChanged<bool> onSelectFullscreen;
  final ValueChanged<String> onSelectPointerMode;
  final VoidCallback onToggleMute;
  final ValueChanged<int> onMusicVolumeChanged;
  final ValueChanged<int> onSfxVolumeChanged;

  const InGameOptionsTab({
    super.key,
    required this.game,
    required this.settings,
    required this.effectiveVideoFilter,
    required this.isFullscreen,
    required this.isTrackpadMode,
    required this.onSelectGameOption,
    required this.onSelectFullscreen,
    required this.onSelectPointerMode,
    required this.onToggleMute,
    required this.onMusicVolumeChanged,
    required this.onSfxVolumeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isMobileHost = Platform.isAndroid || Platform.isIOS;
    final showTouchInputMode =
        viewportWidth < 900 || isTrackpadMode || isMobileHost;

    return SingleChildScrollView(
      key: const ValueKey('tab_options'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Graphics & Aspect Ratio
          _LiveStampRow(
            label: 'Display Aspect & Filter',
            options: const ['4:3 PIXEL', '4:3 CRT', 'STRETCH'],
            currentValue: effectiveVideoFilter,
            onSelect: (val) => onSelectGameOption('videoFilter', val),
          ),
          const SizedBox(height: 8),

          // 2. Window / Fullscreen Mode (desktop only; mobile is always immersive)
          if (!isMobileHost) ...[
            _LiveStampRow(
              label: 'Window Mode (F11)',
              options: const ['WINDOWED', 'FULLSCREEN'],
              currentValue: isFullscreen ? 'FULLSCREEN' : 'WINDOWED',
              onSelect: (val) => onSelectFullscreen(val == 'FULLSCREEN'),
            ),
            const SizedBox(height: 8),
          ],

          // 3. Dialogue Mode (hidden when GUIO_NOSPEECH is set)
          if (!game.hasNoSpeech) ...[
            _LiveStampRow(
              label: 'Dialogue & Subtitles',
              options: const ['VOICE + SUBS', 'VOICE', 'SUBS'],
              currentValue: game.dialogueMode,
              onSelect: (val) => onSelectGameOption('dialogueMode', val),
            ),
            const SizedBox(height: 8),
          ],

          // 4. Touch / Trackpad Input Mode (mobile/compact or when trackpad is active)
          if (showTouchInputMode) ...[
            _LiveStampRow(
              label: 'Touch Input Mode',
              options: const ['DIRECT', 'TRACKPAD'],
              currentValue: isTrackpadMode ? 'TRACKPAD' : 'DIRECT',
              onSelect: onSelectPointerMode,
            ),
            const SizedBox(height: 10),
          ] else
            const SizedBox(height: 2),

          // 5. Live Audio Volume Sliders & Mute Toggle
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F1E8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF121212), width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Music Volume: ${(settings.musicVolume / 255 * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF121212),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      toggled: settings.mute,
                      label: settings.mute ? 'Unmute Audio' : 'Mute Audio',
                      child: Tooltip(
                        message: settings.mute
                            ? 'Unmute game audio'
                            : 'Mute all game audio',
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: onToggleMute,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: settings.mute
                                    ? const Color(0xFFE6192E)
                                    : const Color(0xFF121212),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                settings.mute ? 'Unmute Audio' : 'Mute Audio',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFFFFFFF),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: (settings.musicVolume / 255.0).clamp(0.0, 1.0),
                  activeColor: const Color(0xFF121212),
                  onChanged: (v) => onMusicVolumeChanged((v * 255).round()),
                ),
                Text(
                  'Sound Effects & Speech: ${(settings.sfxVolume / 255 * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF121212),
                  ),
                ),
                Slider(
                  value: (settings.sfxVolume / 255.0).clamp(0.0, 1.0),
                  activeColor: const Color(0xFF121212),
                  onChanged: (v) => onSfxVolumeChanged((v * 255).round()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveStampRow extends StatelessWidget {
  final String label;
  final List<String> options;
  final String currentValue;
  final ValueChanged<String> onSelect;

  const _LiveStampRow({
    required this.label,
    required this.options,
    required this.currentValue,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F1E8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF121212), width: 2),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF121212),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 6,
              children: options.map((choice) {
                final isSelected = choice == currentValue;
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: '$label: $choice',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => onSelect(choice),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF121212)
                              : const Color(0xFFFFFDF7),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: const Color(0xFF121212),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          choice,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? const Color(0xFFFFFDF7)
                                : const Color(0xFF121212),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
