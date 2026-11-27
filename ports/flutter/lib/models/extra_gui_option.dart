/// Engine-specific per-game boolean option exposed by ScummVM's C++ `MetaEngine`
/// (`MetaEngine::getExtraGuiOptions` or `MetaEngine::buildEngineOptionsWidget`).
class ExtraGuiOption {
  final String configKey;
  final String label;
  final String tooltip;
  final bool defaultState;
  final bool value;
  final bool isOverridden;
  final int groupId;
  final int groupLeaderId;

  const ExtraGuiOption({
    required this.configKey,
    required this.label,
    this.tooltip = '',
    this.defaultState = false,
    required this.value,
    this.isOverridden = false,
    this.groupId = 0,
    this.groupLeaderId = 0,
  });

  /// True when this option controls whether `F5` opens the game's original
  /// in-engine GUI / save-load menu instead of the host menu.
  bool get isOriginalMenuOption =>
      configKey == 'original_gui' ||
      configKey == 'originalsaveload' ||
      configKey == 'original_menus';

  ExtraGuiOption copyWith({
    String? configKey,
    String? label,
    String? tooltip,
    bool? defaultState,
    bool? value,
    bool? isOverridden,
    int? groupId,
    int? groupLeaderId,
  }) {
    return ExtraGuiOption(
      configKey: configKey ?? this.configKey,
      label: label ?? this.label,
      tooltip: tooltip ?? this.tooltip,
      defaultState: defaultState ?? this.defaultState,
      value: value ?? this.value,
      isOverridden: isOverridden ?? this.isOverridden,
      groupId: groupId ?? this.groupId,
      groupLeaderId: groupLeaderId ?? this.groupLeaderId,
    );
  }

  factory ExtraGuiOption.fromJson(Map<String, dynamic> json) {
    final def = json['defaultState'] as bool? ?? false;
    return ExtraGuiOption(
      configKey: json['configKey'] as String? ?? '',
      label: json['label'] as String? ?? '',
      tooltip: json['tooltip'] as String? ?? '',
      defaultState: def,
      value: json['value'] as bool? ?? def,
      isOverridden: json['isOverridden'] as bool? ?? false,
      groupId: json['groupId'] as int? ?? 0,
      groupLeaderId: json['groupLeaderId'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'configKey': configKey,
      'label': label,
      if (tooltip.isNotEmpty) 'tooltip': tooltip,
      'defaultState': defaultState,
      'value': value,
      'isOverridden': isOverridden,
      if (groupId != 0) 'groupId': groupId,
      if (groupLeaderId != 0) 'groupLeaderId': groupLeaderId,
    };
  }
}

