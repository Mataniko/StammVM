import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

/// Selects how the game detail stage background is colored beneath hero artwork.
enum StageColorMode {
  /// Samples dominant chromatic hue from game artwork, shifts warm
  /// ambers/oranges away from muddy brown, and clamps luminance to WCAG AAA.
  sampled,

  /// Borderless Vapor Melt (`C2`): Cohesive `#1A1918` stage with seamless
  /// mirrored hero blur (`58×48` sigma, `315px` throw, no `1px` seam line).
  neutralBleed;

  bool get isNeutralBleed => this == StageColorMode.neutralBleed;

  StageColorMode get next => this == StageColorMode.sampled
      ? StageColorMode.neutralBleed
      : StageColorMode.sampled;

  String toConfigValue() =>
      this == StageColorMode.neutralBleed ? 'neutral' : 'sampled';

  static StageColorMode fromConfigValue(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'neutral' ||
      'neutral_bleed' ||
      'c0' ||
      'c1' ||
      'c2' ||
      'c3' ||
      'c4' =>
        StageColorMode.neutralBleed,
      _ => StageColorMode.sampled,
    };
  }
}

typedef StagePalette = ({
  Color stageTop,
  Color stageBottom,
  Color ambientTint,
});

typedef BleedZoneTriplet = ({
  Color left,
  Color center,
  Color right,
});

/// Pure `dart:ui` artwork palette sampler and WCAG AAA luminance clamper.
class ArtworkStagePalette {
  ArtworkStagePalette._();

  static const Color neutralStageBg = Color(0xFF121215);
  static const Color stageTitleInk = Color(0xFFFAF8F4);
  static const Color stageBylineInk = Color(0xFFF2ECE2);
  static const Color stageMutedInk = Color(0xFFDCD6CA);
  static const Color playButtonBg = Color(0xFFFAF8F4);
  static const Color playButtonFg = Color(0xFF141312);

  /// Max WCAG relative luminance for sampled stage tops (`<= 0.045` guarantees
  /// `>= 10.5:1` contrast with [stageTitleInk] and `>= 9.5:1` with [stageBylineInk]).
  static const double maxStageLuminance = 0.044;

  static final Map<String, StagePalette> _cache = <String, StagePalette>{};
  static final Map<String, BleedZoneTriplet> _seamZonesCache =
      <String, BleedZoneTriplet>{};
  static final Set<String> _inFlight = <String>{};

  /// Notifies listeners when an async artwork sample finishes populating [_cache].
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Evicts cached palette and bleed zones for [artPath] and notifies listeners
  /// so newly downloaded or swapped artwork immediately refreshes stage colors.
  static void invalidate(String artPath) {
    if (artPath.isEmpty) return;
    _cache.remove(artPath);
    _seamZonesCache.remove(artPath);
    _inFlight.remove(artPath);
    revision.value++;
  }

  /// Synchronously returns cached 3-zone (`L / C / R`) chromatic floor tints
  /// for [artPath] when decoded, or [fallback] across all 3 zones until ready.
  static BleedZoneTriplet resolveBleedZones({
    required String? artPath,
    required Color fallback,
  }) {
    if (artPath != null && artPath.isNotEmpty) {
      final cached = _seamZonesCache[artPath];
      if (cached != null) return cached;
    }
    return (left: fallback, center: fallback, right: fallback);
  }

  /// Synchronously returns cached sampled palette if ready; otherwise schedules
  /// a lightweight `32x32` decode and returns deterministic deep-ink fallback.
  static StagePalette resolve({
    required String? artPath,
    required String fallbackId,
  }) {
    if (artPath != null && artPath.isNotEmpty) {
      final cached = _cache[artPath];
      if (cached != null) return cached;
      if (!_inFlight.contains(artPath)) {
        _sampleFileInBackground(artPath, fallbackId: fallbackId);
      }
    }
    return fallbackForGameId(fallbackId);
  }

  /// Explicitly decodes and caches [artPath] (useful in live preload or `tester.runAsync`).
  static Future<StagePalette> warmUpFile(
    String? artPath, {
    required String fallbackId,
  }) async {
    if (artPath == null || artPath.isEmpty) {
      return fallbackForGameId(fallbackId);
    }
    final existing = _cache[artPath];
    if (existing != null) return existing;

    try {
      final file = File(artPath);
      if (!file.existsSync()) return fallbackForGameId(fallbackId);
      final Uint8List bytes = await file.readAsBytes();
      final ui.Codec codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ByteData? rgba = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      if (rgba != null) {
        final palette = computeFromRgbaPixels(rgba, fallbackId: fallbackId);
        _cache[artPath] = palette;
        if (rgba.lengthInBytes >= 32 * 32 * 4) {
          _seamZonesCache[artPath] = _sampleBleedZones(
            rgba,
            palette.ambientTint,
            yMin: 18,
          );
        }
        revision.value++;
        return palette;
      }
    } catch (_) {}
    return fallbackForGameId(fallbackId);
  }

  static void _sampleFileInBackground(
    String artPath, {
    required String fallbackId,
  }) {
    _inFlight.add(artPath);
    warmUpFile(artPath, fallbackId: fallbackId).whenComplete(() {
      _inFlight.remove(artPath);
    });
  }

  /// Extracts dominant chromatic hue from raw RGBA8888 pixels, shifts warm
  /// yellow/orange hues away from muddy brown, and clamps luminance to WCAG AAA.
  static StagePalette computeFromRgbaPixels(
    ByteData rgba, {
    required String fallbackId,
  }) {
    const int binCount = 12;
    final binWeights = List<double>.filled(binCount, 0.0);
    final binCos = List<double>.filled(binCount, 0.0);
    final binSin = List<double>.filled(binCount, 0.0);
    double totalWeight = 0.0;
    double weightedSatSum = 0.0;

    final byteLen = rgba.lengthInBytes;
    final pixelCount = byteLen ~/ 4;
    for (var px = 0; px < pixelCount; px++) {
      final i = px * 4;
      final a = rgba.getUint8(i + 3);
      if (a < 160) continue;

      final r = rgba.getUint8(i) / 255.0;
      final g = rgba.getUint8(i + 1) / 255.0;
      final b = rgba.getUint8(i + 2) / 255.0;

      final maxC = math.max(r, math.max(g, b));
      final minC = math.min(r, math.min(g, b));
      final delta = maxC - minC;
      final l = (maxC + minC) * 0.5;

      // Ignore near-black shadows, blown-out highlights, and neutral/sepia wash.
      if (l < 0.09 || l > 0.90 || delta < 0.07) continue;
      final s = delta / (1.0 - (2.0 * l - 1.0).abs());
      if (s < 0.22) continue;

      double hueDeg;
      if (maxC == r) {
        hueDeg = 60.0 * (((g - b) / delta) % 6.0);
      } else if (maxC == g) {
        hueDeg = 60.0 * (((b - r) / delta) + 2.0);
      } else {
        hueDeg = 60.0 * (((r - g) / delta) + 4.0);
      }
      if (hueDeg < 0.0) hueDeg += 360.0;

      var weight = s * (1.0 - (2.0 * l - 1.0).abs() * 0.40);
      if (pixelCount == 1024) {
        final x = px & 31;
        final y = px >> 5;
        if (x < 8 || x >= 24 || y < 8 || y >= 24) {
          weight *= 1.6;
        }
      }
      // Discount warm skin/parchment/gold-logo band so cool skies & forests win when present.
      if (hueDeg >= 15.0 && hueDeg <= 58.0) {
        weight *= 0.36;
      }

      final bin = (hueDeg ~/ 30) % binCount;
      final rad = hueDeg * (math.pi / 180.0);

      binWeights[bin] += weight;
      binCos[bin] += weight * math.cos(rad);
      binSin[bin] += weight * math.sin(rad);
      totalWeight += weight;
      weightedSatSum += weight * s;
    }

    if (totalWeight < 0.35 ||
        (pixelCount == 1024 && (weightedSatSum / totalWeight) < 0.36)) {
      return fallbackForGameId(fallbackId);
    }

    int bestBin = 0;
    for (var b = 1; b < binCount; b++) {
      if (binWeights[b] > binWeights[bestBin]) {
        bestBin = b;
      }
    }

    // Circular average across winning bin and weak contribution from immediate neighbors.
    final prevBin = (bestBin + binCount - 1) % binCount;
    final nextBin = (bestBin + 1) % binCount;
    final sumCos =
        binCos[bestBin] + 0.35 * (binCos[prevBin] + binCos[nextBin]);
    final sumSin =
        binSin[bestBin] + 0.35 * (binSin[prevBin] + binSin[nextBin]);
    var dominantHue = math.atan2(sumSin, sumCos) * (180.0 / math.pi);
    if (dominantHue < 0.0) dominantHue += 360.0;

    return paletteFromHue(dominantHue);
  }

  /// Shifts yellow/orange/olive hues (`16°..84°`) away from muddy brown while
  /// separating fiery oranges (`Full Throttle`), antique golds (`Monkey Island`),
  /// and sunlit yellow-greens (`Sam & Max`) into distinct rich stage inks.
  static double shiftHueAwayFromMuddyBrown(double hueDeg) {
    final h = ((hueDeg % 360.0) + 360.0) % 360.0;
    if (h >= 16.0 && h <= 36.0) {
      // Map fiery orange/amber into deep vermilion-crimson (9°..16.5°).
      return 9.0 + ((h - 16.0) / 20.0) * 7.5;
    }
    if (h > 36.0 && h <= 58.0) {
      // Map warm parchment/gold into rich mulberry-burgundy (330°..346°).
      return 330.0 + ((h - 36.0) / 22.0) * 16.0;
    }
    if (h > 58.0 && h < 84.0) {
      // Map yellow-olive into deep forest pine (136°..148°).
      return 136.0 + ((h - 58.0) / 26.0) * 12.0;
    }
    return h;
  }

  /// Builds a WCAG AAA [StagePalette] from [rawHueDeg].
  static StagePalette paletteFromHue(double rawHueDeg) {
    final shiftedHue = shiftHueAwayFromMuddyBrown(rawHueDeg);
    final seed = HSLColor.fromAHSL(1.0, shiftedHue, 0.74, 0.28).toColor();
    final stageTop = clampLuminance(seed, targetMaxLuminance: 0.042);
    final stageBottom = clampLuminance(seed, targetMaxLuminance: 0.019);
    final ambientTint =
        HSLColor.fromAHSL(1.0, shiftedHue, 0.76, 0.34).toColor();
    return (
      stageTop: stageTop,
      stageBottom: stageBottom,
      ambientTint: ambientTint,
    );
  }

  /// Deterministic deep print fallback for no-art or monochrome/sepia games.
  static StagePalette fallbackForGameId(String gameId) {
    final lower = gameId.toLowerCase();
    final baseId = lower.contains('-') ? lower.split('-').first : lower;

    final double seedHue = switch (baseId) {
      'samnmax' || 'sammax' => 196.0, // Deep Highway Teal
      'sky' || 'beneath' || 'bass' => 4.0, // Deep Steel Crimson
      'ft' => 14.0, // Deep Biker Ember
      'tentacle' || 'dott' => 276.0, // Deep Cartoon Violet
      'monkey' || 'monkey1' => 334.0, // Deep Pirate Mulberry
      'queen' || 'lure' => 188.0, // Deep Jungle Turquoise
      'monkey2' => 215.0, // Deep Midnight Sapphire
      'kyra' || 'kyra2' || 'kyra3' => 118.0, // Deep Mystic Emerald
      'gob' || 'gob2' || 'gob3' => 198.0, // Deep Cobalt Sky
      'plumbers' => 170.0, // Deep Electric Teal-Cyan
      'kq4' => 282.0, // Deep Royal Sierra Plum
      'grim' => 264.0, // Deep Art Deco Midnight Indigo
      _ => _deterministicFallbackHue(baseId),
    };
    return paletteFromHue(seedHue);
  }

  static double _deterministicFallbackHue(String id) {
    const hues = <double>[212.0, 344.0, 158.0, 272.0, 12.0, 192.0];
    var hash = 0;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return hues[hash % hues.length];
  }

  /// Scales [color] in linear sRGB space so its WCAG relative luminance is at
  /// most [targetMaxLuminance], preserving exact linear chromaticity ratios.
  static Color clampLuminance(
    Color color, {
    required double targetMaxLuminance,
  }) {
    var rLin = _srgbToLinear(color.r);
    var gLin = _srgbToLinear(color.g);
    var bLin = _srgbToLinear(color.b);
    final lum = 0.2126 * rLin + 0.7152 * gLin + 0.0722 * bLin;
    if (lum > targetMaxLuminance && lum > 0.0) {
      final scale = targetMaxLuminance / lum;
      rLin *= scale;
      gLin *= scale;
      bLin *= scale;
    }
    return Color.fromARGB(
      255,
      (_linearToSrgb(rLin) * 255.0).round().clamp(0, 255),
      (_linearToSrgb(gLin) * 255.0).round().clamp(0, 255),
      (_linearToSrgb(bLin) * 255.0).round().clamp(0, 255),
    );
  }

  /// Standard WCAG 2.1 relative luminance (`0.0` black .. `1.0` white).
  static double relativeLuminance(Color c) {
    return 0.2126 * _srgbToLinear(c.r) +
        0.7152 * _srgbToLinear(c.g) +
        0.0722 * _srgbToLinear(c.b);
  }

  /// Standard WCAG 2.1 contrast ratio (`1.0` .. `21.0`).
  static double contrastRatio(Color a, Color b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  static double _srgbToLinear(double c) {
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  static double _linearToSrgb(double lin) {
    final clamped = lin.clamp(0.0, 1.0);
    return clamped <= 0.0031308
        ? clamped * 12.92
        : 1.055 * math.pow(clamped, 1.0 / 2.4).toDouble() - 0.055;
  }

  static double _cleanBleedHue(double rawHue) {
    final h = ((rawHue % 360.0) + 360.0) % 360.0;
    if (h >= 24.0 && h <= 46.0) {
      return 12.0 + ((h - 24.0) / 22.0) * 8.0;
    }
    if (h > 46.0 && h < 82.0) {
      return 132.0 + ((h - 46.0) / 36.0) * 16.0;
    }
    return h;
  }

  static Color _extractRegionTint(
    ByteData rgba, {
    required int xMin,
    required int xMax,
    required int yMin,
    required int yMax,
    required Color fallback,
  }) {
    const int binCount = 12;
    final binWeights = List<double>.filled(binCount, 0.0);
    final binCos = List<double>.filled(binCount, 0.0);
    final binSin = List<double>.filled(binCount, 0.0);
    double totalWeight = 0.0;

    for (var y = yMin; y <= yMax; y++) {
      for (var x = xMin; x <= xMax; x++) {
        final i = (y * 32 + x) * 4;
        if (i + 3 >= rgba.lengthInBytes) continue;
        if (rgba.getUint8(i + 3) < 160) continue;

        final r = rgba.getUint8(i) / 255.0;
        final g = rgba.getUint8(i + 1) / 255.0;
        final b = rgba.getUint8(i + 2) / 255.0;
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final delta = maxC - minC;
        final l = (maxC + minC) * 0.5;
        if (l < 0.07 || l > 0.91 || delta < 0.045) continue;
        final s = delta / (1.0 - (2.0 * l - 1.0).abs());
        if (s < 0.14) continue;

        double hueDeg;
        if (maxC == r) {
          hueDeg = 60.0 * (((g - b) / delta) % 6.0);
        } else if (maxC == g) {
          hueDeg = 60.0 * (((b - r) / delta) + 2.0);
        } else {
          hueDeg = 60.0 * (((r - g) / delta) + 4.0);
        }
        if (hueDeg < 0.0) hueDeg += 360.0;

        var w = s * (1.0 - (2.0 * l - 1.0).abs() * 0.30);
        if (hueDeg >= 24.0 && hueDeg <= 76.0) w *= 0.22;

        final bin = (hueDeg ~/ 30) % binCount;
        final rad = hueDeg * (math.pi / 180.0);
        binWeights[bin] += w;
        binCos[bin] += w * math.cos(rad);
        binSin[bin] += w * math.sin(rad);
        totalWeight += w;
      }
    }

    if (totalWeight < 0.10) {
      final hsl = HSLColor.fromColor(fallback);
      return HSLColor.fromAHSL(1.0, _cleanBleedHue(hsl.hue), 0.80, 0.43)
          .toColor();
    }

    int bestBin = 0;
    for (var b = 1; b < binCount; b++) {
      if (binWeights[b] > binWeights[bestBin]) bestBin = b;
    }
    final prev = (bestBin + binCount - 1) % binCount;
    final next = (bestBin + 1) % binCount;
    final sumCos = binCos[bestBin] + 0.30 * (binCos[prev] + binCos[next]);
    final sumSin = binSin[bestBin] + 0.30 * (binSin[prev] + binSin[next]);
    var hue = math.atan2(sumSin, sumCos) * (180.0 / math.pi);
    if (hue < 0.0) hue += 360.0;
    return HSLColor.fromAHSL(1.0, _cleanBleedHue(hue), 0.82, 0.43).toColor();
  }

  static BleedZoneTriplet _sampleBleedZones(
    ByteData rgba,
    Color fallback, {
    required int yMin,
  }) {
    return (
      left: _extractRegionTint(
        rgba,
        xMin: 0,
        xMax: 10,
        yMin: yMin,
        yMax: 31,
        fallback: fallback,
      ),
      center: _extractRegionTint(
        rgba,
        xMin: 11,
        xMax: 21,
        yMin: yMin,
        yMax: 31,
        fallback: fallback,
      ),
      right: _extractRegionTint(
        rgba,
        xMin: 22,
        xMax: 31,
        yMin: yMin,
        yMax: 31,
        fallback: fallback,
      ),
    );
  }
}

