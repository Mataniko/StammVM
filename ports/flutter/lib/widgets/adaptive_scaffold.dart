import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../theme/app_theme.dart';
import '../app/stammvm_app.dart';

/// AdaptivePageScaffold simplifies UI across pages by unifying
/// CupertinoPageScaffold and Material Scaffold into a single clean declaration.
class AdaptivePageScaffold extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget body;
  final Widget? bottomBar;

  const AdaptivePageScaffold({
    super.key,
    required this.title,
    this.actions,
    required this.body,
    this.bottomBar,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final isCupertino = AppTheme.isCupertino(context, uiStyle);

    if (isCupertino) {
      Widget pageContent = SafeArea(
        child: bottomBar != null
            ? Column(
                children: [
                  Expanded(child: body),
                  bottomBar!,
                ],
              )
            : body,
      );

      return CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: actions != null && actions!.isNotEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: actions!,
                )
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: pageContent,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: actions,
      ),
      body: body,
      bottomNavigationBar: bottomBar,
    );
  }
}

/// AdaptiveSearchField renders a Cupertino or Material search input seamlessly.
class AdaptiveSearchField extends StatelessWidget {
  final String hintText;
  final ValueChanged<String> onChanged;

  const AdaptiveSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final isCupertino = AppTheme.isCupertino(context, uiStyle);

    if (isCupertino) {
      return CupertinoSearchTextField(
        placeholder: hintText,
        style: const TextStyle(color: AppTheme.textLight, fontSize: 14),
        placeholderStyle: const TextStyle(color: AppTheme.textMuted, fontSize: 14),
        itemColor: AppTheme.textMuted,
        onChanged: onChanged,
        onSubmitted: (_) => FocusScope.of(context).unfocus(),
      );
    }

    return SearchBar(
      hintText: hintText,
      hintStyle: WidgetStateProperty.all(
        const TextStyle(color: AppTheme.textMuted, fontSize: 14),
      ),
      leading: const Icon(Icons.search, color: AppTheme.textMuted),
      onChanged: onChanged,
    );
  }
}

/// AdaptiveSwitch renders CupertinoSwitch, M3 Switch, or Fluent ToggleSwitch.
class AdaptiveSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const AdaptiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    if (AppTheme.isCupertino(context, uiStyle)) {
      return CupertinoSwitch(
        value: value,
        activeTrackColor: AppTheme.primaryAmber,
        onChanged: onChanged,
      );
    }
    return Switch(
      value: value,
      activeTrackColor: AppTheme.primaryAmber,
      onChanged: onChanged,
    );
  }
}

/// AdaptiveSlider renders CupertinoSlider, M3 Slider, or Fluent Slider.
class AdaptiveSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  const AdaptiveSlider({
    super.key,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final clampedValue = value.clamp(min, max);

    if (AppTheme.isCupertino(context, uiStyle)) {
      return CupertinoSlider(
        value: clampedValue,
        min: min,
        max: max,
        divisions: divisions,
        activeColor: AppTheme.primaryAmber,
        onChanged: onChanged,
      );
    }
    return Slider(
      value: clampedValue,
      min: min,
      max: max,
      divisions: divisions,
      activeColor: AppTheme.primaryAmber,
      onChanged: onChanged,
    );
  }
}

/// AdaptiveButton renders a primary filled button across design systems.
class AdaptiveButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? backgroundColor;

  const AdaptiveButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);
    final bg = backgroundColor ?? AppTheme.primaryAmber;

    if (AppTheme.isCupertino(context, uiStyle)) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: bg,
        borderRadius: BorderRadius.circular(10),
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// AdaptiveListTile renders an authentic platform list tile item.
class AdaptiveListTile extends StatelessWidget {
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  const AdaptiveListTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final uiStyle = UiStyleScope.of(context);

    if (AppTheme.isCupertino(context, uiStyle)) {
      return Container(
        color: selected ? AppTheme.surfaceElevated : Colors.transparent,
        child: CupertinoListTile(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: trailing ?? const CupertinoListTileChevron(),
          onTap: onTap,
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: ListTile(
        selected: selected,
        selectedTileColor: AppTheme.primaryAmber.withValues(alpha: 0.14),
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailing: trailing,
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
