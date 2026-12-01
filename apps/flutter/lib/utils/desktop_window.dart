import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hive/hive.dart';
import 'package:window_manager/window_manager.dart';

import 'storage_util.dart';

/// Start with three feed columns beside the navigation rail. Keep the whole
/// window inside the monitor's logical work area, including on scaled displays.
/// A remembered [saved] size from the previous session replaces the default
/// when it is usable; it is shrunk to fit and the window stays centered on the
/// primary display, so a vanished or rescaled monitor cannot strand it.
Rect desktopStartupBounds(Rect workArea, {Size? saved}) {
  final maxWidth = math.max(1.0, workArea.width - 32);
  final maxHeight = math.max(1.0, workArea.height - 32);
  if (saved != null &&
      saved.width.isFinite &&
      saved.height.isFinite &&
      saved.width >= 200 &&
      saved.height >= 200) {
    return Rect.fromCenter(
        center: workArea.center,
        width: math.min(saved.width, maxWidth),
        height: math.min(saved.height, maxHeight));
  }
  final scale = math.min(1.0, math.min(maxWidth / 1280, maxHeight / 720));
  return Rect.fromCenter(
      center: workArea.center, width: 1280 * scale, height: 720 * scale);
}

/// Decodes the stored `[width, height]` pair; anything else means "no memory".
Size? decodeDesktopWindowSize(Object? stored) {
  if (stored is! List || stored.length != 2) return null;
  final [w, h] = stored;
  if (w is! num || h is! num) return null;
  return Size(w.toDouble(), h.toDouble());
}

/// Line read by the Windows runner (windows/runner/main.cpp) before the
/// engine starts: `<width> <height> <maximized> <rrggbb>`, logical pixels.
/// A missing size is written as `0 0`, which the runner treats as "default".
String encodeNativeWindowState(Size? size, bool maximized, Color? background) {
  final width = size?.width.round() ?? 0;
  final height = size?.height.round() ?? 0;
  final fields = ['$width', '$height', maximized ? '1' : '0'];
  if (background != null) {
    fields.add(
        (background.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0'));
  }
  return '${fields.join(' ')}\n';
}

/// Remembers the restored (non-maximized) window size and the maximized
/// state, so the next launch reopens the way the user left the window.
/// With a [nativeState] file (Windows) the same facts, plus the app's
/// background colour, are mirrored for the runner, which opens the window
/// at its final place and colour before Flutter starts.
class DesktopWindowMemory with WindowListener, WidgetsBindingObserver {
  DesktopWindowMemory(this._box, {File? nativeState})
      : _nativeState = nativeState;

  final Box _box;
  final File? _nativeState;
  Timer? _saveTimer;
  Color? _background;
  String? _writtenState;

  Size? get savedSize =>
      decodeDesktopWindowSize(_box.get(SettingsBoxKey.desktopWindowSize));

  bool get savedMaximized =>
      _box.get(SettingsBoxKey.desktopWindowMaximized, defaultValue: false) ==
      true;

  void attach() {
    windowManager.addListener(this);
    WidgetsBinding.instance.addObserver(this);
    _writeNativeState();
  }

  /// The colour the next launch should paint before the first frame.
  void rememberBackground(Color color) {
    if (_background == color) return;
    _background = color;
    _writeNativeState();
  }

  void _writeNativeState() {
    final file = _nativeState;
    if (file == null) return;
    final state =
        encodeNativeWindowState(savedSize, savedMaximized, _background);
    if (state == _writtenState) return;
    _writtenState = state;
    unawaited(
        file.writeAsString(state, flush: true).then<void>((_) {}, onError: (_) {
      // Only the launch splash depends on this; keep the session going.
      _writtenState = null;
    }));
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    try {
      final maximized = await windowManager.isMaximized();
      if (maximized != savedMaximized) {
        await _box.put(SettingsBoxKey.desktopWindowMaximized, maximized);
        _writeNativeState();
      }
      if (maximized ||
          await windowManager.isMinimized() ||
          await windowManager.isFullScreen()) {
        return;
      }
      final size = await windowManager.getSize();
      if (size.width < 200 || size.height < 200) return;
      final stored = [size.width.roundToDouble(), size.height.roundToDouble()];
      final previous = savedSize;
      if (previous?.width == stored[0] && previous?.height == stored[1]) return;
      await _box.put(SettingsBoxKey.desktopWindowSize, stored);
      _writeNativeState();
    } catch (_) {
      // Window memory is a convenience; never let it break the session.
    }
  }

  // Window-manager resize events only cover border drags; view metrics also
  // change for snapping and programmatic resizes. The debounce turns a drag
  // into one write.
  @override
  void didChangeMetrics() => _scheduleSave();

  @override
  void onWindowMaximize() => _scheduleSave();

  @override
  void onWindowUnmaximize() => _scheduleSave();
}
