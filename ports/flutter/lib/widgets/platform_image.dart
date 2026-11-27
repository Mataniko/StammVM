import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Web-safe image widget that renders network/asset images on Flutter Web
/// and supports local filesystem paths (`Image.file`) on native platforms.
class PlatformImage extends StatelessWidget {
  final String path;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final AlignmentGeometry alignment;
  final FilterQuality filterQuality;
  final Color? color;
  final BlendMode? colorBlendMode;
  final ImageErrorWidgetBuilder? errorBuilder;

  const PlatformImage(
    this.path, {
    super.key,
    this.fit,
    this.width,
    this.height,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.medium,
    this.color,
    this.colorBlendMode,
    this.errorBuilder,
  });

  static bool _isNetworkUri(String value) {
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('blob:') ||
        lower.startsWith('data:');
  }

  static bool _isAssetPath(String value) {
    return value.startsWith('assets/') || value.startsWith('packages/');
  }

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) {
      return errorBuilder?.call(
            context,
            StateError('Empty image path'),
            null,
          ) ??
          const SizedBox.shrink();
    }

    if (_isNetworkUri(path)) {
      return Image.network(
        path,
        fit: fit,
        width: width,
        height: height,
        alignment: alignment,
        filterQuality: filterQuality,
        color: color,
        colorBlendMode: colorBlendMode,
        errorBuilder: errorBuilder,
      );
    }

    if (kIsWeb || _isAssetPath(path)) {
      final normalized = path.startsWith('/') ? path.substring(1) : path;
      return Image.asset(
        normalized,
        fit: fit,
        width: width,
        height: height,
        alignment: alignment,
        filterQuality: filterQuality,
        color: color,
        colorBlendMode: colorBlendMode,
        errorBuilder: errorBuilder,
      );
    }

    return Image.file(
      File(path),
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      filterQuality: filterQuality,
      color: color,
      colorBlendMode: colorBlendMode,
      errorBuilder: errorBuilder,
    );
  }
}
