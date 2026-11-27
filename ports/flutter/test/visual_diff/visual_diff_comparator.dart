import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads real system UI, monospace, symbol, and Material Icons fonts into the
/// headless Flutter test engine so golden screenshots render authentic typography
/// instead of Ahem fallback boxes.
Future<void> loadStammVMTestFonts() async {
  final segoeFiles = [
    File(r'C:\Windows\Fonts\segoeui.ttf'),
    File(r'C:\Windows\Fonts\segoeuib.ttf'),
    File(r'C:\Windows\Fonts\segoeuii.ttf'),
    File(r'C:\Windows\Fonts\segoeuiz.ttf'),
  ];
  final symFile = File(r'C:\Windows\Fonts\seguisym.ttf');
  final consolasFiles = [
    File(r'C:\Windows\Fonts\consola.ttf'),
    File(r'C:\Windows\Fonts\consolab.ttf'),
  ];

  // Resolve MaterialIcons-Regular.otf relative to the active flutter/dart binary or fallback
  File? materialIconsFile;
  try {
    final exe = File(Platform.resolvedExecutable);
    // Walk up to find flutter SDK root containing bin/cache/artifacts/material_fonts
    Directory dir = exe.parent;
    for (int i = 0; i < 6; i++) {
      final candidate = File(
        '${dir.path}${Platform.pathSeparator}bin${Platform.pathSeparator}cache'
        '${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts'
        '${Platform.pathSeparator}MaterialIcons-Regular.otf',
      );
      if (candidate.existsSync()) {
        materialIconsFile = candidate;
        break;
      }
      final directCandidate = File(
        '${dir.path}${Platform.pathSeparator}artifacts${Platform.pathSeparator}'
        'material_fonts${Platform.pathSeparator}MaterialIcons-Regular.otf',
      );
      if (directCandidate.existsSync()) {
        materialIconsFile = directCandidate;
        break;
      }
      dir = dir.parent;
    }
  } catch (_) {}
  materialIconsFile ??= File(
    r'C:\Users\Mataniko\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );

  if (segoeFiles.any((f) => f.existsSync())) {
    for (final fam in ['Segoe UI', 'Ahem', 'Roboto', '.SF Pro Text']) {
      final loader = FontLoader(fam);
      for (final f in segoeFiles) {
        if (f.existsSync()) {
          final bytes = f.readAsBytesSync();
          loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
      }
      await loader.load();
    }
  }

  if (symFile.existsSync()) {
    final symBytes = symFile.readAsBytesSync();
    final symLoader = FontLoader('Segoe UI Symbol');
    symLoader.addFont(Future.value(ByteData.view(symBytes.buffer)));
    await symLoader.load();
  }

  if (consolasFiles.any((f) => f.existsSync())) {
    for (final fam in ['Consolas', 'Courier New', 'monospace']) {
      final loader = FontLoader(fam);
      for (final f in consolasFiles) {
        if (f.existsSync()) {
          final bytes = f.readAsBytesSync();
          loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        }
      }
      await loader.load();
    }
  }

  if (materialIconsFile.existsSync()) {
    final iconBytes = materialIconsFile.readAsBytesSync();
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(Future.value(ByteData.view(iconBytes.buffer)));
    await iconLoader.load();
  }
}

/// Visual-diffing [LocalFileComparator] for StammVM UI golden tests.
///
/// - Compares rendered widget PNGs against baselines in `ports/flutter/test/goldens/`.
/// - Allows a tiny configurable sub-pixel anti-aliasing tolerance ([maxDiffRate]).
/// - Emits `masterImage`, `testImage`, `maskedDiff`, and `isolatedDiff` PNGs into
///   `ports/flutter/test/failures/` PLUS an interactive side-by-side HTML diff
///   summary (`ports/flutter/test/failures/visual_diff_report.html`) whenever a
///   visual regression is detected (or when `STAMMVM_VISUAL_DIFF_REPORT=1` is set).
class StammVMVisualDiffComparator extends LocalFileComparator {
  final double maxDiffRate;
  final List<_VisualDiffEntry> _entries = [];

  StammVMVisualDiffComparator(
    super.testFile, {
    this.maxDiffRate = 0.0015,
  });

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final goldenFile = _resolveGoldenFile(golden);
    if (!goldenFile.existsSync()) {
      throw TestFailure(
        'Missing golden baseline "${golden.path}" at ${goldenFile.path}.\n'
        'Run `flutter test --update-goldens` to generate or update UI golden screenshots.',
      );
    }

    final List<int> masterBytes = await goldenFile.readAsBytes();
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      masterBytes,
    );

    final withinTolerance =
        result.passed || result.diffPercent <= maxDiffRate;
    final alwaysReport =
        Platform.environment['STAMMVM_VISUAL_DIFF_REPORT'] == '1';

    if (!withinTolerance || alwaysReport) {
      await generateFailureOutput(result, golden, basedir);
      _recordHtmlEntry(golden, result, passed: withinTolerance);
      _writeHtmlReport();
    }
    result.dispose();

    if (!withinTolerance) {
      final pct = (result.diffPercent * 100).toStringAsFixed(3);
      final maxPct = (maxDiffRate * 100).toStringAsFixed(3);
      debugPrint(
        '[VisualDiff] FAILED ${golden.path}: $pct% pixels changed '
        '(max allowed: $maxPct%). See test/failures/visual_diff_report.html',
      );
    }
    return withinTolerance;
  }

  File _resolveGoldenFile(Uri golden) {
    final baseDirPath = Directory.fromUri(basedir).path;
    final rel = golden.path.replaceAll('/', Platform.pathSeparator);
    return File('$baseDirPath${Platform.pathSeparator}$rel');
  }

  void _recordHtmlEntry(
    Uri golden,
    ComparisonResult result, {
    required bool passed,
  }) {
    final fileName = golden.pathSegments.last;
    final stem = fileName.endsWith('.png')
        ? fileName.substring(0, fileName.length - 4)
        : fileName;
    _entries.removeWhere((e) => e.stem == stem);
    _entries.add(
      _VisualDiffEntry(
        stem: stem,
        goldenPath: golden.path,
        diffPercent: result.diffPercent * 100.0,
        passed: passed,
      ),
    );
  }

  void _writeHtmlReport() {
    try {
      final failuresDir = Directory(
        '${Directory.fromUri(basedir).path}${Platform.pathSeparator}failures',
      );
      if (!failuresDir.existsSync()) {
        failuresDir.createSync(recursive: true);
      }
      final reportFile = File(
        '${failuresDir.path}${Platform.pathSeparator}visual_diff_report.html',
      );
      final cards = _entries.map((e) {
        final esc = const HtmlEscape().convert(e.stem);
        final statusColor = e.passed ? '#1ED760' : '#E6192E';
        final statusText = e.passed ? 'PASS' : 'DIFF';
        final pct = e.diffPercent.toStringAsFixed(3);
        return '''
        <section class="card">
          <header>
            <span class="badge" style="background:$statusColor">$statusText · $pct%</span>
            <h2>${const HtmlEscape().convert(e.goldenPath)}</h2>
          </header>
          <div class="grid">
            <figure><figcaption>Baseline (Master)</figcaption><img src="${esc}_masterImage.png"></figure>
            <figure><figcaption>Current Render (Test)</figcaption><img src="${esc}_testImage.png"></figure>
            <figure><figcaption>Masked Diff</figcaption><img src="${esc}_maskedDiff.png"></figure>
            <figure><figcaption>Isolated Diff</figcaption><img src="${esc}_isolatedDiff.png"></figure>
          </div>
        </section>''';
      }).join('\n');

      reportFile.writeAsStringSync('''<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>StammVM Visual Diff Report</title>
  <style>
    body { margin: 0; padding: 24px; background: #121212; color: #F5F5F5; font-family: "Segoe UI", system-ui, sans-serif; }
    h1 { margin: 0 0 6px; font-size: 22px; }
    p.meta { margin: 0 0 24px; color: #8E8E93; font-size: 13px; }
    .card { background: #1C1C1E; border: 1px solid #2C2C2E; border-radius: 10px; padding: 16px; margin-bottom: 24px; }
    .card header { display: flex; align-items: center; gap: 10px; margin-bottom: 14px; }
    .card h2 { margin: 0; font-size: 15px; font-family: Consolas, monospace; }
    .badge { color: #121212; font-weight: 800; font-size: 11px; padding: 3px 8px; border-radius: 4px; font-family: Consolas, monospace; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 12px; }
    figure { margin: 0; background: #0E0E10; border: 1px solid #2C2C2E; border-radius: 6px; padding: 8px; }
    figcaption { font-size: 11px; font-weight: 700; color: #A0A0A0; margin-bottom: 6px; text-transform: uppercase; }
    img { width: 100%; height: auto; display: block; image-rendering: pixelated; }
  </style>
</head>
<body>
  <h1>StammVM UI Visual Diff Report</h1>
  <p class="meta">Generated by StammVMVisualDiffComparator · Update intentional changes via <code>flutter test --update-goldens</code></p>
  $cards
</body>
</html>
''');
    } catch (_) {}
  }
}

class _VisualDiffEntry {
  final String stem;
  final String goldenPath;
  final double diffPercent;
  final bool passed;

  const _VisualDiffEntry({
    required this.stem,
    required this.goldenPath,
    required this.diffPercent,
    required this.passed,
  });
}

