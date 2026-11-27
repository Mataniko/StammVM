import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'visual_diff/visual_diff_comparator.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadStammVMTestFonts();

  final testRoot = Directory.current.path.endsWith('flutter')
      ? '${Directory.current.path}${Platform.pathSeparator}test${Platform.pathSeparator}_config.dart'
      : '${Directory.current.path}${Platform.pathSeparator}ports${Platform.pathSeparator}flutter${Platform.pathSeparator}test${Platform.pathSeparator}_config.dart';

  goldenFileComparator = StammVMVisualDiffComparator(Uri.file(testRoot));
  await testMain();
}

