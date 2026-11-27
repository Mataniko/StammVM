import 'dart:io';

class BinaryResolverService {
  static final List<String> _candidateRelativePaths = [
    r'build\StammVM.exe',
    r'build\bin\StammVM.exe',
    r'..\build\StammVM.exe',
    r'..\..\build\StammVM.exe',
    r'StammVM.exe',
    'build/StammVM',
    'build/bin/StammVM',
    'StammVM',
  ];

  /// Resolves the absolute path to the StammVM native executable.
  /// Checks [customPath] first if provided, followed by the directory of the
  /// running Flutter executable (where StammVM.exe sits alongside StammVM_UI.exe),
  /// and then candidate paths relative to the current working directory.
  static String? findExecutable({String? customPath}) {
    if (customPath != null && customPath.trim().isNotEmpty) {
      final f = File(customPath.trim());
      if (f.existsSync()) return f.absolute.path;
    }

    final searchRoots = <String>{
      tryResolveExeDir(),
      Directory.current.path,
      Directory.current.parent.path,
      Directory.current.parent.parent.path,
    }..removeWhere((p) => p.isEmpty);

    for (final root in searchRoots) {
      for (final rel in _candidateRelativePaths) {
        final candidate = File('$root${Platform.pathSeparator}$rel');
        if (candidate.existsSync()) {
          return candidate.absolute.path;
        }
      }
    }

    return null;
  }

  static String tryResolveExeDir() {
    try {
      return File(Platform.resolvedExecutable).parent.path;
    } catch (_) {
      return '';
    }
  }
}

