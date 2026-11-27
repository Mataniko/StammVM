import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../view_models/settings_view_model.dart';
import '../views/settings_view.dart';

class SettingsPage extends StatelessWidget {
  final AppSettings? settings;
  final ValueChanged<AppSettings>? onSettingsChanged;
  final SettingsViewModel? viewModel;
  final VoidCallback? onBack;
  final Future<int> Function({void Function(int done, int total)? onProgress})?
      onDownloadMissingArtwork;
  final Future<void> Function()? onClearArtworkCache;

  const SettingsPage({
    super.key,
    this.settings,
    this.onSettingsChanged,
    this.viewModel,
    this.onBack,
    this.onDownloadMissingArtwork,
    this.onClearArtworkCache,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        child: SettingsView(
          settings: settings,
          onSettingsChanged: onSettingsChanged,
          viewModel: viewModel,
          onBack: onBack ?? (canPop ? () => Navigator.of(context).maybePop() : null),
          onDownloadMissingArtwork: onDownloadMissingArtwork,
          onClearArtworkCache: onClearArtworkCache,
        ),
      ),
    );
  }
}
