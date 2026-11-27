import 'package:flutter/material.dart';
import '../models/game.dart';
import '../view_models/scanner_view_model.dart';
import '../views/scanner_view.dart';

class ScannerPage extends StatelessWidget {
  final ValueChanged<List<Game>>? onImportGames;
  final ScannerViewModel? viewModel;
  final VoidCallback? onCancel;

  const ScannerPage({
    super.key,
    this.onImportGames,
    this.viewModel,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        child: ScannerView(
          viewModel: viewModel,
          onImportGames: onImportGames ?? (_) {},
          onCancel: onCancel ?? (canPop ? () => Navigator.of(context).maybePop() : null),
        ),
      ),
    );
  }
}
