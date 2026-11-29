import 'dart:async';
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

/// Remembers the restored (non-maximized) window size and the maximized
/// state, so the next launch reopens the way the user left the window.
class DesktopWindowMemory with WindowListener, WidgetsBindingObserver {
  DesktopWindowMemory(this._box);

  final Box _box;
  Timer? _saveTimer;

  Size? get savedSize =>
      decodeDesktopWindowSize(_box.get(SettingsBoxKey.desktopWindowSize));

  bool get savedMaximized =>
      _box.get(SettingsBoxKey.desktopWindowMaximized, defaultValue: false) ==
      true;

  void attach() {
    windowManager.addListener(this);
    WidgetsBinding.instance.addObserver(this);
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
