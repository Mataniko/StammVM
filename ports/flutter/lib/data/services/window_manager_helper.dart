import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';

final class _RECT extends ffi.Struct {
  @ffi.Int32()
  external int left;
  @ffi.Int32()
  external int top;
  @ffi.Int32()
  external int right;
  @ffi.Int32()
  external int bottom;
}

final class _ICONINFO extends ffi.Struct {
  @ffi.Int32()
  external int fIcon;
  @ffi.Uint32()
  external int xHotspot;
  @ffi.Uint32()
  external int yHotspot;
  @ffi.IntPtr()
  external int hbmMask;
  @ffi.IntPtr()
  external int hbmColor;
}

typedef _FindWindowWNative = ffi.IntPtr Function(
  ffi.Pointer<Utf16> lpClassName,
  ffi.Pointer<Utf16> lpWindowName,
);
typedef _FindWindowWDart = int Function(
  ffi.Pointer<Utf16> lpClassName,
  ffi.Pointer<Utf16> lpWindowName,
);

typedef _GetForegroundWindowNative = ffi.IntPtr Function();
typedef _GetForegroundWindowDart = int Function();

typedef _GetWindowRectNative = ffi.Int32 Function(
  ffi.IntPtr hWnd,
  ffi.Pointer<_RECT> lpRect,
);
typedef _GetWindowRectDart = int Function(
  int hWnd,
  ffi.Pointer<_RECT> lpRect,
);

typedef _GetClientRectNative = ffi.Int32 Function(
  ffi.IntPtr hWnd,
  ffi.Pointer<_RECT> lpRect,
);
typedef _GetClientRectDart = int Function(
  int hWnd,
  ffi.Pointer<_RECT> lpRect,
);

typedef _AdjustWindowRectExNative = ffi.Int32 Function(
  ffi.Pointer<_RECT> lpRect,
  ffi.Uint32 dwStyle,
  ffi.Int32 bMenu,
  ffi.Uint32 dwExStyle,
);
typedef _AdjustWindowRectExDart = int Function(
  ffi.Pointer<_RECT> lpRect,
  int dwStyle,
  int bMenu,
  int dwExStyle,
);

typedef _SetWindowPosNative = ffi.Int32 Function(
  ffi.IntPtr hWnd,
  ffi.IntPtr hWndInsertAfter,
  ffi.Int32 x,
  ffi.Int32 y,
  ffi.Int32 cx,
  ffi.Int32 cy,
  ffi.Uint32 uFlags,
);
typedef _SetWindowPosDart = int Function(
  int hWnd,
  int hWndInsertAfter,
  int x,
  int y,
  int cx,
  int cy,
  int uFlags,
);

typedef _GetWindowLongPtrWNative = ffi.IntPtr Function(
  ffi.IntPtr hWnd,
  ffi.Int32 nIndex,
);
typedef _GetWindowLongPtrWDart = int Function(
  int hWnd,
  int nIndex,
);

typedef _SetWindowLongPtrWNative = ffi.IntPtr Function(
  ffi.IntPtr hWnd,
  ffi.Int32 nIndex,
  ffi.IntPtr dwNewLong,
);
typedef _SetWindowLongPtrWDart = int Function(
  int hWnd,
  int nIndex,
  int dwNewLong,
);

typedef _GetClassLongPtrWNative = ffi.IntPtr Function(
  ffi.IntPtr hWnd,
  ffi.Int32 nIndex,
);
typedef _GetClassLongPtrWDart = int Function(
  int hWnd,
  int nIndex,
);

typedef _SetWindowTextWNative = ffi.Int32 Function(
  ffi.IntPtr hWnd,
  ffi.Pointer<Utf16> lpString,
);
typedef _SetWindowTextWDart = int Function(
  int hWnd,
  ffi.Pointer<Utf16> lpString,
);

typedef _SendMessageWNative = ffi.IntPtr Function(
  ffi.IntPtr hWnd,
  ffi.Uint32 msg,
  ffi.IntPtr wParam,
  ffi.IntPtr lParam,
);
typedef _SendMessageWDart = int Function(
  int hWnd,
  int msg,
  int wParam,
  int lParam,
);

typedef _GetSystemMetricsNative = ffi.Int32 Function(ffi.Int32 nIndex);
typedef _GetSystemMetricsDart = int Function(int nIndex);

typedef _CreateIconIndirectNative = ffi.IntPtr Function(
  ffi.Pointer<_ICONINFO> piconinfo,
);
typedef _CreateIconIndirectDart = int Function(
  ffi.Pointer<_ICONINFO> piconinfo,
);

typedef _DestroyIconNative = ffi.Int32 Function(ffi.IntPtr hIcon);
typedef _DestroyIconDart = int Function(int hIcon);

typedef _CreateBitmapNative = ffi.IntPtr Function(
  ffi.Int32 nWidth,
  ffi.Int32 nHeight,
  ffi.Uint32 nPlanes,
  ffi.Uint32 nBitCount,
  ffi.Pointer<ffi.Void> lpBits,
);
typedef _CreateBitmapDart = int Function(
  int nWidth,
  int nHeight,
  int nPlanes,
  int nBitCount,
  ffi.Pointer<ffi.Void> lpBits,
);

typedef _DeleteObjectNative = ffi.Int32 Function(ffi.IntPtr ho);
typedef _DeleteObjectDart = int Function(int ho);

/// Native Win32 window manager helper for transitioning between the StammVM
/// launcher window and a clean 4:3 / fullscreen game window with game title and icon.
class WindowManagerHelper {
  WindowManagerHelper._();

  static const int _gwlStyle = -16;
  static const int _gwlExStyle = -20;
  static const int _wsOverlappedWindow = 0x00CF0000;
  static const int _wsPopup = 0x80000000;
  static const int _wsVisible = 0x10000000;

  static const int _swpNoZOrder = 0x0004;
  static const int _swpFrameChanged = 0x0020;
  static const int _swpShowWindow = 0x0040;

  static const int _smCxScreen = 0;
  static const int _smCyScreen = 1;

  static const int _wmSetIcon = 0x0080;
  static const int _iconSmall = 0;
  static const int _iconBig = 1;
  static const int _gclpHicon = -14;
  static const int _gclpHiconSm = -34;

  static bool _bindingsLoaded = false;
  static _FindWindowWDart? _findWindowW;
  static _GetForegroundWindowDart? _getForegroundWindow;
  static _GetWindowRectDart? _getWindowRect;
  static _GetClientRectDart? _getClientRect;
  static _AdjustWindowRectExDart? _adjustWindowRectEx;
  static _SetWindowPosDart? _setWindowPos;
  static _GetWindowLongPtrWDart? _getWindowLongPtrW;
  static _SetWindowLongPtrWDart? _setWindowLongPtrW;
  static _GetClassLongPtrWDart? _getClassLongPtrW;
  static _SetWindowTextWDart? _setWindowTextW;
  static _SendMessageWDart? _sendMessageW;
  static _GetSystemMetricsDart? _getSystemMetrics;
  static _CreateIconIndirectDart? _createIconIndirect;
  static _DestroyIconDart? _destroyIcon;
  static _CreateBitmapDart? _createBitmap;
  static _DeleteObjectDart? _deleteObject;

  static bool _hasSavedLauncherRect = false;
  static int _savedLeft = 100;
  static int _savedTop = 100;
  static int _savedWidth = 1280;
  static int _savedHeight = 800;
  static int _savedStyle = 0;
  static int _customGameIcon = 0;

  static bool _ensureBindings() {
    if (!Platform.isWindows ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return false;
    }
    if (_bindingsLoaded) return true;
    try {
      final user32 = ffi.DynamicLibrary.open('user32.dll');
      final gdi32 = ffi.DynamicLibrary.open('gdi32.dll');

      _findWindowW = user32
          .lookupFunction<_FindWindowWNative, _FindWindowWDart>('FindWindowW');
      _getForegroundWindow = user32.lookupFunction<_GetForegroundWindowNative,
          _GetForegroundWindowDart>('GetForegroundWindow');
      _getWindowRect = user32.lookupFunction<_GetWindowRectNative,
          _GetWindowRectDart>('GetWindowRect');
      _getClientRect = user32.lookupFunction<_GetClientRectNative,
          _GetClientRectDart>('GetClientRect');
      _adjustWindowRectEx = user32.lookupFunction<_AdjustWindowRectExNative,
          _AdjustWindowRectExDart>('AdjustWindowRectEx');
      _setWindowPos = user32.lookupFunction<_SetWindowPosNative,
          _SetWindowPosDart>('SetWindowPos');
      _getWindowLongPtrW = user32.lookupFunction<_GetWindowLongPtrWNative,
          _GetWindowLongPtrWDart>('GetWindowLongPtrW');
      _setWindowLongPtrW = user32.lookupFunction<_SetWindowLongPtrWNative,
          _SetWindowLongPtrWDart>('SetWindowLongPtrW');
      _getClassLongPtrW = user32.lookupFunction<_GetClassLongPtrWNative,
          _GetClassLongPtrWDart>('GetClassLongPtrW');
      _setWindowTextW = user32.lookupFunction<_SetWindowTextWNative,
          _SetWindowTextWDart>('SetWindowTextW');
      _sendMessageW = user32.lookupFunction<_SendMessageWNative,
          _SendMessageWDart>('SendMessageW');
      _getSystemMetrics = user32.lookupFunction<_GetSystemMetricsNative,
          _GetSystemMetricsDart>('GetSystemMetrics');
      _createIconIndirect = user32.lookupFunction<_CreateIconIndirectNative,
          _CreateIconIndirectDart>('CreateIconIndirect');
      _destroyIcon = user32.lookupFunction<_DestroyIconNative,
          _DestroyIconDart>('DestroyIcon');

      _createBitmap = gdi32.lookupFunction<_CreateBitmapNative,
          _CreateBitmapDart>('CreateBitmap');
      _deleteObject = gdi32.lookupFunction<_DeleteObjectNative,
          _DeleteObjectDart>('DeleteObject');

      _bindingsLoaded = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  static int _findFlutterWindow() {
    if (!_ensureBindings()) return 0;
    final classNamePtr = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16();
    try {
      final hwnd = _findWindowW!(classNamePtr, ffi.nullptr);
      if (hwnd != 0) return hwnd;
      return _getForegroundWindow!();
    } finally {
      calloc.free(classNamePtr);
    }
  }

  /// Transitions the native Win32 window into in-game mode:
  /// - Saves the launcher window rect & style
  /// - Sets the window title to [gameTitle]
  /// - Sets a 32x32 window icon from [iconBitmapPath] if available
  /// - Switches to fullscreen or ensures at least a 1024x768 4:3 window if the launcher was narrow
  static void enterGameMode({
    required String gameTitle,
    required bool fullscreen,
    String? iconBitmapPath,
  }) {
    if (!Platform.isWindows) return;
    try {
      final hwnd = _findFlutterWindow();
      if (hwnd == 0) return;

      if (!_hasSavedLauncherRect) {
        final rectPtr = calloc<_RECT>();
        try {
          if (_getWindowRect!(hwnd, rectPtr) != 0) {
            _savedLeft = rectPtr.ref.left;
            _savedTop = rectPtr.ref.top;
            _savedWidth = rectPtr.ref.right - rectPtr.ref.left;
            _savedHeight = rectPtr.ref.bottom - rectPtr.ref.top;
            _savedStyle = _getWindowLongPtrW!(hwnd, _gwlStyle);
            _hasSavedLauncherRect = true;
          }
        } finally {
          calloc.free(rectPtr);
        }
      }

      // Set clean game title on the native window
      final cleanTitle = _stripParentheticalMetadata(gameTitle);
      final titlePtr = cleanTitle.toNativeUtf16();
      try {
        _setWindowTextW!(hwnd, titlePtr);
      } finally {
        calloc.free(titlePtr);
      }

      // Set window icon from bitmap if available
      if (iconBitmapPath != null && iconBitmapPath.isNotEmpty) {
        _applyWindowIconFromPath(hwnd, iconBitmapPath);
      }

      if (fullscreen) {
        _applyBorderlessFullscreen(hwnd);
      } else {
        _ensureCrispWindowedGameRect(hwnd);
      }
    } catch (_) {}
  }

  /// Toggles between borderless fullscreen and windowed mode while in-game.
  static void setFullscreen(bool fullscreen) {
    if (!Platform.isWindows) return;
    try {
      final hwnd = _findFlutterWindow();
      if (hwnd == 0) return;

      if (fullscreen) {
        _applyBorderlessFullscreen(hwnd);
      } else {
        final baseStyle = _savedStyle != 0
            ? ((_savedStyle & ~_wsPopup) | _wsOverlappedWindow | _wsVisible)
            : (_wsOverlappedWindow | _wsVisible);
        _setWindowLongPtrW!(hwnd, _gwlStyle, baseStyle);
        if (_hasSavedLauncherRect &&
            _savedWidth >= 960 &&
            _savedHeight >= 720) {
          _setWindowPos!(
            hwnd,
            0,
            _savedLeft,
            _savedTop,
            _savedWidth,
            _savedHeight,
            _swpNoZOrder | _swpFrameChanged | _swpShowWindow,
          );
        } else {
          _resizeToCentered4By3ClientArea(hwnd, 1024, 768);
        }
      }
    } catch (_) {}
  }

  /// Restores the saved launcher window rect, style, title ("StammVM"), and original icon.
  static void restoreLauncherMode() {
    if (!Platform.isWindows) return;
    try {
      final hwnd = _findFlutterWindow();
      if (hwnd == 0) return;

      final titlePtr = 'StammVM'.toNativeUtf16();
      try {
        _setWindowTextW!(hwnd, titlePtr);
      } finally {
        calloc.free(titlePtr);
      }

      // Restore original class icons
      final origSmall = _getClassLongPtrW!(hwnd, _gclpHiconSm);
      final origBig = _getClassLongPtrW!(hwnd, _gclpHicon);
      _sendMessageW!(hwnd, _wmSetIcon, _iconSmall, origSmall);
      _sendMessageW!(hwnd, _wmSetIcon, _iconBig, origBig);

      if (_customGameIcon != 0) {
        _destroyIcon!(_customGameIcon);
        _customGameIcon = 0;
      }

      if (_hasSavedLauncherRect) {
        if (_savedStyle != 0) {
          _setWindowLongPtrW!(hwnd, _gwlStyle, _savedStyle);
        }
        _setWindowPos!(
          hwnd,
          0,
          _savedLeft,
          _savedTop,
          _savedWidth,
          _savedHeight,
          _swpNoZOrder | _swpFrameChanged | _swpShowWindow,
        );
        _hasSavedLauncherRect = false;
      }
    } catch (_) {}
  }

  static void _applyBorderlessFullscreen(int hwnd) {
    final currentStyle = _getWindowLongPtrW!(hwnd, _gwlStyle);
    final fullscreenStyle =
        (currentStyle & ~_wsOverlappedWindow) | _wsPopup | _wsVisible;
    _setWindowLongPtrW!(hwnd, _gwlStyle, fullscreenStyle);

    final screenW = _getSystemMetrics!(_smCxScreen);
    final screenH = _getSystemMetrics!(_smCyScreen);
    _setWindowPos!(
      hwnd,
      0,
      0,
      0,
      screenW > 0 ? screenW : 1920,
      screenH > 0 ? screenH : 1080,
      _swpNoZOrder | _swpFrameChanged | _swpShowWindow,
    );
  }

  static void _ensureCrispWindowedGameRect(int hwnd) {
    final clientRect = calloc<_RECT>();
    try {
      if (_getClientRect!(hwnd, clientRect) != 0) {
        final clientW = clientRect.ref.right - clientRect.ref.left;
        final clientH = clientRect.ref.bottom - clientRect.ref.top;
        if (clientW < 960 || clientH < 720) {
          _resizeToCentered4By3ClientArea(hwnd, 1024, 768);
        }
      }
    } finally {
      calloc.free(clientRect);
    }
  }

  static void _resizeToCentered4By3ClientArea(
    int hwnd,
    int desiredClientW,
    int desiredClientH,
  ) {
    final style = _getWindowLongPtrW!(hwnd, _gwlStyle);
    final exStyle = _getWindowLongPtrW!(hwnd, _gwlExStyle);
    final rectPtr = calloc<_RECT>();
    try {
      rectPtr.ref.left = 0;
      rectPtr.ref.top = 0;
      rectPtr.ref.right = desiredClientW;
      rectPtr.ref.bottom = desiredClientH;
      _adjustWindowRectEx!(rectPtr, style, 0, exStyle);

      final winW = rectPtr.ref.right - rectPtr.ref.left;
      final winH = rectPtr.ref.bottom - rectPtr.ref.top;
      final screenW = _getSystemMetrics!(_smCxScreen);
      final screenH = _getSystemMetrics!(_smCyScreen);
      final x = screenW > winW ? (screenW - winW) ~/ 2 : 60;
      final y = screenH > winH ? (screenH - winH) ~/ 2 : 40;

      _setWindowPos!(
        hwnd,
        0,
        x,
        y,
        winW,
        winH,
        _swpNoZOrder | _swpFrameChanged | _swpShowWindow,
      );
    } finally {
      calloc.free(rectPtr);
    }
  }

  static String _stripParentheticalMetadata(String title) {
    final parenIdx = title.indexOf(' (');
    if (parenIdx > 0 && title.endsWith(')')) {
      return title.substring(0, parenIdx).trim();
    }
    return title;
  }

  static void _applyWindowIconFromPath(int hwnd, String path) {
    final file = File(path);
    if (!file.existsSync()) return;

    final bgra32 = _decodeBmpTo32x32Bgra(file);
    if (bgra32 == null) return;

    final colorPtr = calloc<ffi.Uint8>(32 * 32 * 4);
    final maskPtr = calloc<ffi.Uint8>(32 * 4); // 32 rows * 4 bytes (32 bits)
    final iconInfoPtr = calloc<_ICONINFO>();

    try {
      colorPtr.asTypedList(32 * 32 * 4).setAll(0, bgra32);

      final hbmColor = _createBitmap!(32, 32, 1, 32, colorPtr.cast());
      final hbmMask = _createBitmap!(32, 32, 1, 1, maskPtr.cast());
      if (hbmColor == 0 || hbmMask == 0) {
        if (hbmColor != 0) _deleteObject!(hbmColor);
        if (hbmMask != 0) _deleteObject!(hbmMask);
        return;
      }

      iconInfoPtr.ref.fIcon = 1;
      iconInfoPtr.ref.xHotspot = 0;
      iconInfoPtr.ref.yHotspot = 0;
      iconInfoPtr.ref.hbmMask = hbmMask;
      iconInfoPtr.ref.hbmColor = hbmColor;

      final hIcon = _createIconIndirect!(iconInfoPtr);
      _deleteObject!(hbmColor);
      _deleteObject!(hbmMask);

      if (hIcon != 0) {
        if (_customGameIcon != 0) {
          _destroyIcon!(_customGameIcon);
        }
        _customGameIcon = hIcon;
        _sendMessageW!(hwnd, _wmSetIcon, _iconSmall, hIcon);
        _sendMessageW!(hwnd, _wmSetIcon, _iconBig, hIcon);
      }
    } finally {
      calloc.free(iconInfoPtr);
      calloc.free(maskPtr);
      calloc.free(colorPtr);
    }
  }

  /// Parses an uncompressed 24-bit or 32-bit Windows `.bmp` file and downscales
  /// it into a top-down 32x32 BGRA buffer for `CreateBitmap`.
  static Uint8List? _decodeBmpTo32x32Bgra(File file) {
    try {
      final bytes = file.readAsBytesSync();
      if (bytes.length < 54) return null;
      // Check 'BM' signature
      if (bytes[0] != 0x42 || bytes[1] != 0x4D) return null;

      final bd = ByteData.sublistView(bytes);
      final pixelOffset = bd.getUint32(10, Endian.little);
      final srcW = bd.getInt32(18, Endian.little);
      final rawH = bd.getInt32(22, Endian.little);
      final bpp = bd.getUint16(28, Endian.little);
      final compression = bd.getUint32(30, Endian.little);

      if (srcW <= 0 || rawH == 0 || (bpp != 24 && bpp != 32)) return null;
      if (compression != 0 && compression != 3) return null;

      final srcH = rawH.abs();
      final bottomUp = rawH > 0;
      final bytesPerPixel = bpp ~/ 8;
      final rowStride = ((srcW * bytesPerPixel + 3) ~/ 4) * 4;

      final out = Uint8List(32 * 32 * 4);
      for (var dy = 0; dy < 32; dy++) {
        final sy = (dy * srcH) ~/ 32;
        final srcRow = bottomUp ? (srcH - 1 - sy) : sy;
        for (var dx = 0; dx < 32; dx++) {
          final sx = (dx * srcW) ~/ 32;
          final srcIdx = pixelOffset + srcRow * rowStride + sx * bytesPerPixel;
          final dstIdx = (dy * 32 + dx) * 4;
          if (srcIdx + bytesPerPixel <= bytes.length) {
            out[dstIdx] = bytes[srcIdx]; // B
            out[dstIdx + 1] = bytes[srcIdx + 1]; // G
            out[dstIdx + 2] = bytes[srcIdx + 2]; // R
            out[dstIdx + 3] = 255; // A
          }
        }
      }
      return out;
    } catch (_) {
      return null;
    }
  }
}
