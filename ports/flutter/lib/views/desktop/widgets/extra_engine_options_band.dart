import 'package:flutter/material.dart';
import '../../../models/game.dart';

/// Specification card band exposing per-game C++ `MetaEngine` boolean options
/// (`ExtraGuiOption` checkboxes such as `Enable the original GUI and Menu`,
/// `Load modded audio`, `Show alternative intro`, etc.) with `<kbd>` keycap hints.
class ExtraEngineOptionsBand extends StatelessWidget {
  final Game game;
  final bool isPortraitMobile;
  final void Function(String field, String value) onStampOption;

  const ExtraEngineOptionsBand({
    super.key,
    required this.game,
    required this.isPortraitMobile,
    required this.onStampOption,
  });

  static const Color _overrideInk = Color(0xFF9E2B06);

  @override
  Widget build(BuildContext context) {
    if (game.extraGuiOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    final hasExtraOverrides = game.extraGuiOptions.any(
      (opt) =>
          opt.isOverridden ||
          game.overriddenFields.contains('extra:${opt.configKey}') ||
          opt.value != opt.defaultState,
    );

    final origShortcut = game.originalMenuShortcut;

    return Container(
      key: const ValueKey('extra_engine_options_band'),
      decoration: const BoxDecoration(
        color: Color(0xFFF5F1E6),
        border: Border(
          top: BorderSide(color: Color(0xFFE0DACB), width: 1),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        isPortraitMobile ? 12 : 16,
        9,
        isPortraitMobile ? 12 : 16,
        11,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'ENGINE & EDITION OPTIONS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4A4640),
                      letterSpacing: 0.5,
                    ),
                  ),
                  if (hasExtraOverrides)
                    const Text(
                      '● CUSTOM',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: _overrideInk,
                        fontFamilyFallback: ['Segoe UI Symbol'],
                      ),
                    ),
                  if (origShortcut != null)
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _KeycapHint(
                          keyLabel: origShortcut.label.toUpperCase(),
                          actionLabel: 'Original Menu',
                        ),
                        _KeycapHint(
                          keyLabel: 'Ctrl+F5',
                          actionLabel: 'StammVM Menu',
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: game.extraGuiOptions.map((opt) {
                  final enabled = game.isExtraOptionEnabled(opt);
                  final isOverridden =
                      game.isFieldOverridden('extra:${opt.configKey}');
                  return ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth,
                    ),
                    child: _ExtraOptionCheckStamp(
                      option: opt,
                      enabled: enabled,
                      isOverridden: isOverridden,
                      onToggle: () => onStampOption(
                        'extra:${opt.configKey}',
                        (!opt.value).toString(),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KeycapHint extends StatelessWidget {
  final String keyLabel;
  final String actionLabel;

  const _KeycapHint({
    required this.keyLabel,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
          decoration: BoxDecoration(
            color: const Color(0xFFFAF8F3),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFFC9C2B2)),
            boxShadow: const [
              BoxShadow(
                color: Color(0xFFD5CFC0),
                offset: Offset(0, 1),
                blurRadius: 0,
              ),
            ],
          ),
          child: Text(
            keyLabel,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF181715),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          actionLabel,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF4A4640),
          ),
        ),
      ],
    );
  }
}

class _ExtraOptionCheckStamp extends StatelessWidget {
  final ExtraGuiOption option;
  final bool enabled;
  final bool isOverridden;
  final VoidCallback onToggle;

  const _ExtraOptionCheckStamp({
    required this.option,
    required this.enabled,
    required this.isOverridden,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final checked = option.value;
    final Color activeColor = isOverridden
        ? ExtraEngineOptionsBand._overrideInk
        : const Color(0xFF181715);

    Widget chip = Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          key: ValueKey('extra_opt_${option.configKey}'),
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onToggle : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: checked ? activeColor : const Color(0xFFEDE8DC),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: checked
                    ? activeColor
                    : (isOverridden
                        ? ExtraEngineOptionsBand._overrideInk
                        : const Color(0xFFD5CFC0)),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 13,
                  height: 13,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: checked
                        ? const Color(0xFFFAF8F4)
                        : const Color(0xFFFAF8F3),
                    borderRadius: BorderRadius.circular(2.5),
                    border: Border.all(
                      color: checked
                          ? const Color(0xFFFAF8F4)
                          : const Color(0xFF6B655C),
                      width: 1.2,
                    ),
                  ),
                  child: checked
                      ? Icon(
                          Icons.check,
                          size: 10,
                          color: activeColor,
                        )
                      : null,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    option.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: checked
                          ? const Color(0xFFFAF8F4)
                          : const Color(0xFF282623),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (option.tooltip.isNotEmpty) {
      chip = Tooltip(
        message: option.tooltip,
        waitDuration: const Duration(milliseconds: 350),
        child: chip,
      );
    }
    return Semantics(
      button: true,
      checked: checked,
      enabled: enabled,
      label: option.label,
      child: chip,
    );
  }
}
