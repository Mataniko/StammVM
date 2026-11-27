import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/services/stammvm_ffi_service.dart';
import '../../models/game.dart';

/// "Save Game" tab inside the F5 pause overlay.
///
/// Displays scene/demo save-lock guidance when saving is temporarily disallowed,
/// the `AUTO SAVE` status bar with manual trigger, the Quick Save description
/// row, and the 3x3 grid of manual save slots `1..9`.
class InGameSaveTab extends StatelessWidget {
  final Game game;
  final List<SaveSlotEntry> saveSlots;
  final int selectedSaveSlot;
  final int saveRefreshGen;
  final bool canSaveCurrently;
  final bool hasSaveBanner;
  final TextEditingController saveDescController;
  final FocusNode? saveDescFocusNode;
  final int? confirmingOverwriteSlot;
  final VoidCallback? onCancelOverwrite;
  final VoidCallback onSaveDescEdited;
  final ValueChanged<int> onSaveToSlot;
  final void Function(int slotNum, SaveSlotEntry? existing) onTapSaveSlotCard;
  final VoidCallback onSaveAutoNow;

  const InGameSaveTab({
    super.key,
    required this.game,
    required this.saveSlots,
    required this.selectedSaveSlot,
    required this.saveRefreshGen,
    required this.canSaveCurrently,
    required this.hasSaveBanner,
    required this.saveDescController,
    this.saveDescFocusNode,
    this.confirmingOverwriteSlot,
    this.onCancelOverwrite,
    required this.onSaveDescEdited,
    required this.onSaveToSlot,
    required this.onTapSaveSlotCard,
    required this.onSaveAutoNow,
  });

  @override
  Widget build(BuildContext context) {
    final boxColor = game.boxColor;
    final selectedExisting =
        saveSlots.where((s) => s.slot == selectedSaveSlot).firstOrNull;
    final isDemo = game.extra.toLowerCase().contains('demo') ||
        game.title.toLowerCase().contains('demo');
    final autoSave = saveSlots.where((s) => s.isAutosave).firstOrNull;

    return Column(
      key: const ValueKey('tab_save_game'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canSaveCurrently && !hasSaveBanner) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3CD),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF121212), width: 1.5),
            ),
            child: Text(
              isDemo
                  ? 'Saving is disabled in this demo version (${game.cleanTitle} Demo).'
                  : 'Saving is not available during this scene or cutscene. Press Esc in-game to skip intro sequences.',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF121212),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _AutoSaveStatusBar(autoSave: autoSave, onSaveAutoNow: onSaveAutoNow),
        const SizedBox(height: 10),
        _QuickSaveRow(
          boxColor: boxColor,
          selectedSaveSlot: selectedSaveSlot,
          selectedExisting: selectedExisting,
          saveDescController: saveDescController,
          saveDescFocusNode: saveDescFocusNode,
          confirmingOverwriteSlot: confirmingOverwriteSlot,
          onCancelOverwrite: onCancelOverwrite,
          onSaveDescEdited: onSaveDescEdited,
          onSaveToSlot: onSaveToSlot,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.5,
            ),
            itemCount: 9,
            itemBuilder: (context, index) {
              final slotNum = index + 1;
              final existing =
                  saveSlots.where((s) => s.slot == slotNum).firstOrNull;
              return _SaveSlotCard(
                slotNum: slotNum,
                existing: existing,
                gameMonogram: game.monogram,
                boxColor: boxColor,
                isLoadMode: false,
                isSelected: selectedSaveSlot == slotNum,
                saveRefreshGen: saveRefreshGen,
                onTap: () => onTapSaveSlotCard(slotNum, existing),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// "Load Game" tab inside the F5 pause overlay.
///
/// Renders the pinned `Slot 0` Auto Save card (with `AUTO SAVE` badge and
/// one-tap restore), followed by the grid of populated manual save slots, or
/// a clean empty state when no saves exist yet.
class InGameLoadTab extends StatelessWidget {
  final Game game;
  final List<SaveSlotEntry> saveSlots;
  final int saveRefreshGen;
  final ValueChanged<int> onLoadFromSlot;

  const InGameLoadTab({
    super.key,
    required this.game,
    required this.saveSlots,
    required this.saveRefreshGen,
    required this.onLoadFromSlot,
  });

  @override
  Widget build(BuildContext context) {
    final boxColor = game.boxColor;
    final autoSave = saveSlots.where((s) => s.isAutosave).firstOrNull;
    final manualSaves = saveSlots.where((s) => !s.isAutosave).toList();

    if (autoSave == null && manualSaves.isEmpty) {
      return const Center(
        key: ValueKey('tab_load_empty'),
        child: Text(
          'No saved games found yet.\nStammVM automatically creates an Auto Save every 5 minutes and on exit,\nor you can create manual saves in the "Save Game" tab.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF555555),
            height: 1.4,
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('tab_load_game'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (autoSave != null) ...[
          _AutoSaveLoadCard(
            autoSave: autoSave,
            boxColor: boxColor,
            saveRefreshGen: saveRefreshGen,
            onLoad: () => onLoadFromSlot(autoSave.slot),
          ),
          const SizedBox(height: 10),
        ],
        if (manualSaves.isNotEmpty) ...[
          if (autoSave != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Manual Saves (${manualSaves.length})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF777777),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.45,
              ),
              itemCount: manualSaves.length,
              itemBuilder: (context, index) {
                final entry = manualSaves[index];
                return _SaveSlotCard(
                  slotNum: entry.slot,
                  existing: entry,
                  gameMonogram: game.monogram,
                  boxColor: boxColor,
                  isLoadMode: true,
                  isSelected: false,
                  saveRefreshGen: saveRefreshGen,
                  onTap: () => onLoadFromSlot(entry.slot),
                );
              },
            ),
          ),
        ] else if (autoSave != null)
          const Expanded(
            child: Center(
              child: Text(
                'No manual saves yet. Use the "Save Game" tab to save to slots 1–9.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF888888),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AutoSaveStatusBar extends StatelessWidget {
  final SaveSlotEntry? autoSave;
  final VoidCallback onSaveAutoNow;

  const _AutoSaveStatusBar({
    required this.autoSave,
    required this.onSaveAutoNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'AUTO SAVE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFFFFF),
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              autoSave != null
                  ? 'Active · Automatically saved every 5 min & on exit (Last: ${autoSave!.description.replaceFirst('AUTO · ', '')})'
                  : 'Active · Automatically saved every 5 min & on exit to library',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF14532D),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Save Auto Now',
            child: Tooltip(
              message: 'Trigger an immediate Auto Save (Slot 0)',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onSaveAutoNow,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'Save Auto Now',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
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
    );
  }
}

class _QuickSaveRow extends StatelessWidget {
  final Color boxColor;
  final int selectedSaveSlot;
  final SaveSlotEntry? selectedExisting;
  final TextEditingController saveDescController;
  final FocusNode? saveDescFocusNode;
  final int? confirmingOverwriteSlot;
  final VoidCallback? onCancelOverwrite;
  final VoidCallback onSaveDescEdited;
  final ValueChanged<int> onSaveToSlot;

  const _QuickSaveRow({
    required this.boxColor,
    required this.selectedSaveSlot,
    required this.selectedExisting,
    required this.saveDescController,
    this.saveDescFocusNode,
    this.confirmingOverwriteSlot,
    this.onCancelOverwrite,
    required this.onSaveDescEdited,
    required this.onSaveToSlot,
  });

  @override
  Widget build(BuildContext context) {
    final isConfirmingOverwrite =
        confirmingOverwriteSlot == selectedSaveSlot && selectedExisting != null;
    final actionLabel = selectedExisting != null
        ? 'Overwrite Slot $selectedSaveSlot'
        : 'Save to Slot $selectedSaveSlot';

    return Row(
      children: [
        Expanded(
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF121212), width: 2),
            ),
            child: Center(
              child: TextField(
                controller: saveDescController,
                focusNode: saveDescFocusNode,
                onChanged: (_) => onSaveDescEdited(),
                onSubmitted: (_) => onSaveToSlot(selectedSaveSlot),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF121212),
                ),
                decoration: const InputDecoration(
                  hintText: 'Save description...',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (isConfirmingOverwrite) ...[
          Semantics(
            button: true,
            label: 'Confirm Overwrite Slot $selectedSaveSlot?',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('confirm_overwrite_slot_btn'),
                onTap: () => onSaveToSlot(selectedSaveSlot),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: const Color(0xFF121212), width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xFF121212),
                        offset: Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      'Confirm Overwrite Slot $selectedSaveSlot?',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFFFFFF),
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
            label: 'Cancel',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('cancel_overwrite_slot_btn'),
                onTap: onCancelOverwrite,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F1E8),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: const Color(0xFF121212), width: 2),
                  ),
                  child: const Center(
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF121212),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ] else
          Semantics(
            button: true,
            label: actionLabel,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const ValueKey('save_to_slot_btn'),
                onTap: () => onSaveToSlot(selectedSaveSlot),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: boxColor,
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: const Color(0xFF121212), width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xFF121212),
                        offset: Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      actionLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF121212),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SlotThumbnail extends StatelessWidget {
  final Uint8List? thumbnailBytes;
  final String? thumbnailPath;
  final String keyPrefix;
  final int slotNum;
  final int saveRefreshGen;
  final String fallbackLabel;
  final double fallbackFontSize;
  final FontWeight fallbackFontWeight;
  final Color fallbackColor;

  const _SlotThumbnail({
    required this.thumbnailBytes,
    required this.thumbnailPath,
    required this.keyPrefix,
    required this.slotNum,
    required this.saveRefreshGen,
    required this.fallbackLabel,
    required this.fallbackFontSize,
    required this.fallbackFontWeight,
    required this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    if (thumbnailBytes != null) {
      return Image.memory(
        thumbnailBytes!,
        key: ValueKey(
          '${keyPrefix}_${slotNum}_${saveRefreshGen}_${thumbnailBytes!.length}',
        ),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.none,
      );
    }
    if (thumbnailPath != null && File(thumbnailPath!).existsSync()) {
      return Image.file(
        File(thumbnailPath!),
        key: ValueKey('${keyPrefix}_file_${slotNum}_$saveRefreshGen'),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.none,
      );
    }
    return Center(
      child: Text(
        fallbackLabel,
        style: TextStyle(
          fontSize: fallbackFontSize,
          fontWeight: fallbackFontWeight,
          color: fallbackColor,
        ),
      ),
    );
  }
}

class _SaveSlotCard extends StatelessWidget {
  final int slotNum;
  final SaveSlotEntry? existing;
  final String gameMonogram;
  final Color boxColor;
  final bool isLoadMode;
  final bool isSelected;
  final int saveRefreshGen;
  final VoidCallback onTap;

  const _SaveSlotCard({
    required this.slotNum,
    required this.existing,
    required this.gameMonogram,
    required this.boxColor,
    required this.isLoadMode,
    required this.isSelected,
    required this.saveRefreshGen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final entry = existing;
    final isAutosave = entry?.isAutosave == true || slotNum == 0;

    return Semantics(
      button: true,
      selected: isSelected,
      label: isLoadMode ? 'Load Slot $slotNum' : 'Select Slot $slotNum',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? boxColor.withValues(alpha: 0.2)
                  : const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFF121212),
                width: isSelected ? 3 : 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    color: const Color(0xFF181818),
                    child: _SlotThumbnail(
                      thumbnailBytes: entry?.thumbnailBytes,
                      thumbnailPath: entry?.thumbnailPath,
                      keyPrefix: 'slot',
                      slotNum: slotNum,
                      saveRefreshGen: saveRefreshGen,
                      fallbackLabel: entry != null
                          ? (isAutosave ? 'AUTO' : gameMonogram)
                          : 'Empty Slot $slotNum',
                      fallbackFontSize: entry != null ? 18 : 11,
                      fallbackFontWeight: FontWeight.w800,
                      fallbackColor:
                          entry != null ? boxColor : const Color(0xFF888888),
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  color: isSelected
                      ? const Color(0xFF121212)
                      : const Color(0xFFF4F1E8),
                  child: Row(
                    children: [
                      if (isAutosave) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'AUTO',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          isAutosave
                              ? (entry != null
                                  ? 'Autosave · ${entry.description.replaceFirst('AUTO · ', '')}'
                                  : 'Empty Autosave')
                              : 'Slot $slotNum · ${entry?.description ?? 'Empty'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? const Color(0xFFFFFDF7)
                                : const Color(0xFF121212),
                          ),
                        ),
                      ),
                      if (isLoadMode && entry != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121212),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'Load',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFFFFF),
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
      ),
    );
  }
}

class _AutoSaveLoadCard extends StatelessWidget {
  final SaveSlotEntry autoSave;
  final Color boxColor;
  final int saveRefreshGen;
  final VoidCallback onLoad;

  const _AutoSaveLoadCard({
    required this.autoSave,
    required this.boxColor,
    required this.saveRefreshGen,
    required this.onLoad,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF16A34A), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0xFF121212),
            offset: Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 90,
              height: 60,
              child: Container(
                color: const Color(0xFF181818),
                child: _SlotThumbnail(
                  thumbnailBytes: autoSave.thumbnailBytes,
                  thumbnailPath: autoSave.thumbnailPath,
                  keyPrefix: 'autosave',
                  slotNum: autoSave.slot,
                  saveRefreshGen: saveRefreshGen,
                  fallbackLabel: 'AUTO',
                  fallbackFontSize: 14,
                  fallbackFontWeight: FontWeight.w900,
                  fallbackColor: boxColor,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'AUTO SAVE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            autoSave.description.replaceFirst('AUTO · ', ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF121212),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Saved automatically every 5 min and on exit',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF666666),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Center(
                child: Semantics(
                  button: true,
                  label: 'Load Auto Save',
                  child: Tooltip(
                    message: 'Restore the latest Auto Save (Slot 0)',
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onLoad,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFF121212),
                              width: 1.5,
                            ),
                          ),
                          child: const Text(
                            'Load Auto Save',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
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
    );
  }
}
