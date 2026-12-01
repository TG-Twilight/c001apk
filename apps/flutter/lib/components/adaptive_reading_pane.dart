import 'package:flutter/material.dart';

import 'feed_navigation.dart';
import 'keyboard_scroll_region.dart';
import 'app_navigation_history.dart';
import 'reading_presentation.dart';

enum ReadingMode { automatic, enabled, disabled }

class _ReadingSnapshot {
  const _ReadingSnapshot(
      this.trail, this.cursor, this.sidebarVisible, this.offsets);
  final List<String> trail;
  final int cursor;
  final bool sidebarVisible;
  final Map<String, List<double>> offsets;
}

/// Keeps the original page mounted while a detail is read beside it. The same
/// detail becomes full width when the window can no longer fit both panes.
class AdaptiveReadingPane extends StatefulWidget {
  const AdaptiveReadingPane(
      {super.key,
      required this.child,
      required this.detailBuilder,
      this.readingListenable,
      this.mode = ReadingMode.automatic});

  final Widget child;
  final ReadingMode mode;

  /// Set while a detail covers [child], so hosts can yield shared chrome such
  /// as the floating navigation capsule to the reading toolbar.
  final ValueNotifier<bool>? readingListenable;
  final Widget Function(BuildContext, String, VoidCallback) detailBuilder;

  @override
  State<AdaptiveReadingPane> createState() => AdaptiveReadingPaneState();
}

class AdaptiveReadingPaneState extends State<AdaptiveReadingPane> {
  String? _selectedId;
  LocalHistoryEntry? _history;
  bool _disposing = false;
  bool _canSplit = false;
  bool _sidebarVisible = true;
  final _trail = <String>[];
  final _details = <String, Widget>{};
  final _detailKeys = <String, GlobalKey>{};
  final _savedOffsets = <String, List<double>>{};
  final _scheduledRestores = <String>{};
  final _supplements = <String, Widget>{};
  int _cursor = -1;
  AppNavigationHistory? _navigationHistory;
  ModalRoute<dynamic>? _route;
  late final _historyClient = ReadingHistoryClient(
    canGoForward: () => _cursor + 1 < _trail.length,
    goForward: _forward,
    discardForward: _discardForward,
    reset: reset,
    save: _save,
    restore: _restore,
    cancelRestore: () => _savedOffsets.remove(_selectedId),
  );

  Object _save() {
    final offsets = Map<String, List<double>>.from(_savedOffsets);
    for (final entry in _detailKeys.entries) {
      final context = entry.value.currentContext;
      if (context != null && !offsets.containsKey(entry.key)) {
        offsets[entry.key] =
            AppNavigationHistory.scrollPositions(context, skipOffstage: false)
                .map((p) => p.pixels)
                .toList();
      }
    }
    return _ReadingSnapshot(List.of(_trail), _cursor, _sidebarVisible, offsets);
  }

  void _restore(Object value) {
    if (value is! _ReadingSnapshot) return;
    _trail.addAll(value.trail);
    _cursor = value.cursor;
    _sidebarVisible = value.sidebarVisible;
    _savedOffsets.addAll(value.offsets);
    _selectedId = _cursor >= 0 ? _trail[_cursor] : null;
    if (_selectedId != null) _ensureDetail(_selectedId!);
    _ensureHistory();
  }

  void _ensureDetail(String id) {
    _details.putIfAbsent(id, () => widget.detailBuilder(context, id, close));
    _restoreDetail(id);
  }

  void _restoreDetail(String id) {
    if (!_savedOffsets.containsKey(id) || !_scheduledRestores.add(id)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduledRestores.remove(id);
      if (!mounted) return;
      final context = _detailKeys[id]?.currentContext;
      final offsets = _savedOffsets[id];
      if (context == null || offsets == null) return;
      final positions =
          AppNavigationHistory.scrollPositions(context, skipOffstage: false);
      var done = positions.length >= offsets.length;
      for (var i = 0; i < positions.length && i < offsets.length; i++) {
        final position = positions[i];
        if (!position.hasContentDimensions) {
          done = false;
          continue;
        }
        if (position.maxScrollExtent < offsets[i]) done = false;
        position.jumpTo(offsets[i]
            .clamp(position.minScrollExtent, position.maxScrollExtent));
      }
      if (done) _savedOffsets.remove(id);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final history = AppNavigationHistoryScope.maybeOf(context);
    final route = ModalRoute.of(context);
    if (_route != null) _navigationHistory?.unregister(_route!, _historyClient);
    _navigationHistory = history;
    _route = route;
    if (route != null) history?.register(route, _historyClient);
  }

  void _discardForward() {
    if (_cursor + 1 < _trail.length) {
      setState(() {
        _trail.removeRange(_cursor + 1, _trail.length);
        _details.removeWhere((id, _) => !_trail.contains(id));
        _detailKeys.removeWhere((id, _) => !_trail.contains(id));
        _savedOffsets.removeWhere((id, _) => !_trail.contains(id));
        _supplements.removeWhere((id, _) => !_trail.contains(id));
      });
    }
  }

  void _forward() {
    if (_cursor + 1 >= _trail.length) return;
    _navigationHistory?.cancelRouteRestore();
    setState(() => _selectedId = _trail[++_cursor]);
    _ensureDetail(_selectedId!);
    _ensureHistory();
  }

  void _ensureHistory() {
    if (_history != null || _route == null || _cursor < 0) return;
    _history = LocalHistoryEntry(onRemove: () {
      _history = null;
      if (!_disposing && mounted) {
        setState(() {
          _cursor--;
          _selectedId = _cursor >= 0 ? _trail[_cursor] : null;
          if (_selectedId != null) _ensureDetail(_selectedId!);
        });
        // LocalHistoryRoute finishes its dismissal bookkeeping after this
        // callback. Re-adding synchronously corrupts that bookkeeping.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_disposing) _ensureHistory();
        });
      }
    });
    _route!.addLocalHistoryEntry(_history!);
  }

  bool _open(String id) {
    if (!_canSplit || ModalRoute.of(context)?.isCurrent != true) return false;
    if (_selectedId == id) return true;
    _navigationHistory?.cancelRestore();
    _navigationHistory?.discardForward();
    _discardForward();
    setState(() {
      _trail.add(id);
      if (_trail.length > 8) _trail.removeAt(0);
      _cursor = _trail.length - 1;
      _selectedId = id;
      _details.removeWhere((id, _) => !_trail.contains(id));
      _detailKeys.removeWhere((id, _) => !_trail.contains(id));
      _savedOffsets.removeWhere((id, _) => !_trail.contains(id));
      _supplements.removeWhere((id, _) => !_trail.contains(id));
      _ensureDetail(id);
    });
    _ensureHistory();
    return true;
  }

  void close() => _history?.remove();

  void reset() {
    _disposing = true;
    _history?.remove();
    _disposing = false;
    if (!mounted) return;
    setState(() {
      _history = null;
      _cursor = -1;
      _selectedId = null;
      _trail.clear();
      _details.clear();
      _detailKeys.clear();
      _savedOffsets.clear();
      _supplements.clear();
    });
  }

  @override
  void dispose() {
    _disposing = true;
    if (_route != null) _navigationHistory?.unregister(_route!, _historyClient);
    _history?.remove();
    super.dispose();
  }

  void _toggleSupport() => setState(() => _sidebarVisible = !_sidebarVisible);

  void _publishReading(bool reading) {
    final listenable = widget.readingListenable;
    if (listenable == null || listenable.value == reading) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) listenable.value = _selectedId != null;
    });
  }

  @override
  void didUpdateWidget(AdaptiveReadingPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.readingListenable != widget.readingListenable) {
      oldWidget.readingListenable?.value = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final size = constraints.biggest;
        final media = MediaQuery.of(context);
        final scale = readingTextScale(context);
        final minimumWidth = widget.mode == ReadingMode.automatic &&
                media.size.shortestSide < 600
            ? double.infinity
            : 720.0;
        _canSplit = widget.mode != ReadingMode.disabled &&
            size.width >= minimumWidth * scale;
        final reading = _selectedId != null;
        _publishReading(reading);
        final geometry = ReadingGeometry.compute(
            size: size,
            padding: readingInsets(context),
            scale: scale,
            wantSupport: _sidebarVisible);
        final showSupport = reading && geometry.showSupport;
        final supplement = _supplements[_selectedId];
        final colors = Theme.of(context).colorScheme;
        // LocalHistoryEntry alone does not notify Flutter 3.24's native back
        // bridge. PopScope keeps Android back inside the app while reading.
        return PopScope(
          canPop: _selectedId == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) close();
          },
          child: ColoredBox(
            color: reading ? readingBackdrop(colors) : Colors.transparent,
            child: CustomMultiChildLayout(
              delegate: _ReadingLayoutDelegate(
                geometry: geometry,
                reading: reading,
                showSupport: showSupport,
                hasList: true,
                detailIds: _details.keys.toList(),
              ),
              children: [
                LayoutId(
                  id: _ReadingSlot.list,
                  child: Offstage(
                    offstage: reading && !showSupport,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: showSupport,
                      removeBottom: showSupport,
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(showSupport ? 28 : 0),
                        child: FeedNavigation(
                          compact: showSupport,
                          openFeed: _open,
                          selectedId: _selectedId,
                          child: ExcludeFocus(
                              excluding: reading && !showSupport,
                              child: ExcludeSemantics(
                                  excluding: reading && !showSupport,
                                  child: KeyboardScrollRegion(
                                      child: widget.child))),
                        ),
                      ),
                    ),
                  ),
                ),
                for (final entry in _details.entries)
                  LayoutId(
                    key: _detailKeys.putIfAbsent(entry.key, GlobalKey.new),
                    id: entry.key,
                    child: Offstage(
                      offstage: entry.key != _selectedId,
                      child: TickerMode(
                        enabled: entry.key == _selectedId,
                        child: ExcludeFocus(
                          excluding: entry.key != _selectedId,
                          child: ReadingPaneControls(
                            supportAvailable: geometry.supportFits,
                            supportVisible: showSupport,
                            onToggleSupport: _toggleSupport,
                            child: ReadingBodyPane(
                              floating: geometry.floating,
                              child: KeyboardScrollRegion(
                                autofocus: entry.key == _selectedId,
                                child: FeedNavigation(
                                  openFeed: _open,
                                  selectedId: _selectedId,
                                  child: NotificationListener<
                                      ScrollMetricsNotification>(
                                    onNotification: (_) {
                                      _restoreDetail(entry.key);
                                      return false;
                                    },
                                    child:
                                        NotificationListener<ReadingSupplement>(
                                      onNotification: (notice) {
                                        if (_trail.contains(notice.id)) {
                                          setState(() =>
                                              _supplements[notice.id] =
                                                  notice.child);
                                        }
                                        return true;
                                      },
                                      child: entry.value,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (supplement != null)
                  LayoutId(
                    id: _ReadingSlot.supplement,
                    child: Offstage(
                      offstage: !showSupport,
                      child: SingleChildScrollView(
                        key: const ValueKey('reading-supplement'),
                        child: supplement,
                      ),
                    ),
                  ),
                LayoutId(
                  id: _ReadingSlot.header,
                  child: Offstage(
                    offstage: !showSupport,
                    child: _ContinueHeader(onCollapse: _toggleSupport),
                  ),
                ),
              ],
            ),
          ),
        );
      });
}

/// Shared text scale for reading widths, limited like the article typography.
double readingTextScale(BuildContext context) =>
    (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1.0, 1.5);

/// System insets for the floating panes. Hosts may add their own chrome to
/// `padding` (the floating navigation capsule reserves its height there), but
/// that chrome yields while reading, so only real system insets count.
EdgeInsets readingInsets(BuildContext context) {
  final inherited = MediaQuery.paddingOf(context);
  final system = MediaQueryData.fromView(View.of(context)).padding;
  return EdgeInsets.only(
    top: inherited.top < system.top ? inherited.top : system.top,
    bottom: inherited.bottom < system.bottom ? inherited.bottom : system.bottom,
  );
}

/// Window background behind the floating reading panes. It also fills the
/// margins, so gaps and panes read as one surface family without rules.
Color readingBackdrop(ColorScheme colors) => colors.surfaceContainer;

/// Pane geometry for wide reading: a readable body pane and an optional
/// supporting pane on its right. The body stays centered in the available
/// content area whenever the supporting pane still fits beside it.
class ReadingGeometry {
  const ReadingGeometry._({
    required this.floating,
    required this.supportFits,
    required this.showSupport,
    required this.body,
    required this.support,
  });

  static const gap = 24.0;
  static const radius = 28.0;

  factory ReadingGeometry.compute({
    required Size size,
    required EdgeInsets padding,
    required double scale,
    required bool wantSupport,
  }) {
    final width = size.width, height = size.height;
    if (width < 600 || height < 320) {
      return ReadingGeometry._(
          floating: false,
          supportFits: false,
          showSupport: false,
          body: Offset.zero & size,
          support: Rect.zero);
    }
    final margin = width >= 840 ? 24.0 : 16.0;
    final top = padding.top + 12;
    final bottom = padding.bottom + 12;
    final preferred = (700.0 * scale).clamp(680.0, 760.0);
    // The supporting pane prefers to sit in the right gutter of a centered
    // body, so it takes 360 only when that gutter has room.
    final gutter = (width - preferred) / 2 - gap - margin;
    final supportWidth = gutter.clamp(320.0, 360.0);
    final supportFits =
        width - 2 * margin - gap - supportWidth >= 600 && height >= 320 * scale;
    final showSupport = supportFits && wantSupport;
    final bodyWidth = showSupport
        ? preferred.clamp(0.0, width - 2 * margin - gap - supportWidth)
        : preferred.clamp(0.0, width - 2 * margin);
    // The body is centered on its own; with the supporting pane it only
    // shifts left as far as needed to keep the pane inside the margin.
    var left = (width - bodyWidth) / 2;
    if (showSupport) {
      left =
          left.clamp(margin, width - margin - supportWidth - gap - bodyWidth);
    }
    final paneHeight = (height - top - bottom).clamp(0.0, height);
    return ReadingGeometry._(
      floating: true,
      supportFits: supportFits,
      showSupport: showSupport,
      body: Rect.fromLTWH(left, top, bodyWidth, paneHeight),
      support: showSupport
          ? Rect.fromLTWH(left + bodyWidth + gap, top, supportWidth, paneHeight)
          : Rect.zero,
    );
  }

  final bool floating, supportFits, showSupport;
  final Rect body, support;
}

enum _ReadingSlot { list, supplement, header }

class _ReadingLayoutDelegate extends MultiChildLayoutDelegate {
  _ReadingLayoutDelegate({
    required this.geometry,
    required this.reading,
    required this.showSupport,
    required this.hasList,
    required this.detailIds,
  });

  final ReadingGeometry geometry;
  final bool reading, showSupport, hasList;
  final List<Object> detailIds;

  @override
  void performLayout(Size size) {
    final support = geometry.support;
    var cursor = support.top;
    if (hasChild(_ReadingSlot.supplement)) {
      if (showSupport) {
        // With the list below, the author and facts take at most 60% and
        // scroll on their own; the list keeps the rest.
        final measured = layoutChild(
            _ReadingSlot.supplement,
            BoxConstraints(
                minWidth: support.width,
                maxWidth: support.width,
                maxHeight: hasList ? support.height * .6 : support.height));
        positionChild(_ReadingSlot.supplement, support.topLeft);
        cursor += measured.height + 16;
      } else {
        layoutChild(_ReadingSlot.supplement, BoxConstraints.tight(Size.zero));
        positionChild(_ReadingSlot.supplement, Offset.zero);
      }
    }
    if (hasChild(_ReadingSlot.header)) {
      if (showSupport) {
        final header = layoutChild(
            _ReadingSlot.header, BoxConstraints.tightFor(width: support.width));
        positionChild(_ReadingSlot.header, Offset(support.left, cursor));
        cursor += header.height;
      } else {
        layoutChild(_ReadingSlot.header, BoxConstraints.tight(Size.zero));
        positionChild(_ReadingSlot.header, Offset.zero);
      }
    }
    if (hasChild(_ReadingSlot.list)) {
      final rect = reading && showSupport
          ? Rect.fromLTRB(support.left, cursor, support.right,
              support.bottom < cursor ? cursor : support.bottom)
          : Offset.zero & size;
      layoutChild(_ReadingSlot.list, BoxConstraints.tight(rect.size));
      positionChild(_ReadingSlot.list, rect.topLeft);
    }
    for (final id in detailIds) {
      if (!hasChild(id)) continue;
      layoutChild(id, BoxConstraints.tight(geometry.body.size));
      positionChild(id, geometry.body.topLeft);
    }
  }

  @override
  bool shouldRelayout(_ReadingLayoutDelegate oldDelegate) => true;
}

class _ContinueHeader extends StatelessWidget {
  const _ContinueHeader({required this.onCollapse});
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 4),
        child: Row(children: [
          Expanded(
            child: Text('继续浏览',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            tooltip: '收起辅助栏',
            onPressed: onCollapse,
            icon: const Icon(Icons.keyboard_tab),
          ),
        ]),
      );
}

/// Lets a detail page place the supporting-pane switch in its own toolbar.
class ReadingPaneControls extends InheritedWidget {
  const ReadingPaneControls({
    super.key,
    required this.supportAvailable,
    required this.supportVisible,
    required this.onToggleSupport,
    required super.child,
  });

  final bool supportAvailable, supportVisible;
  final VoidCallback onToggleSupport;

  static ReadingPaneControls? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReadingPaneControls>();

  @override
  bool updateShouldNotify(ReadingPaneControls oldWidget) =>
      supportAvailable != oldWidget.supportAvailable ||
      supportVisible != oldWidget.supportVisible;
}

/// The detail surface. Floating panes take the system insets into their outer
/// margins, so the page inside does not pad for them again.
class ReadingBodyPane extends StatelessWidget {
  const ReadingBodyPane(
      {super.key, required this.floating, required this.child});
  final bool floating;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.removePadding(
        context: context,
        removeTop: floating,
        removeBottom: floating,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(floating ? ReadingGeometry.radius : 0)),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      );
}

/// Standalone detail routes use the same panes as embedded reading; the
/// supporting pane holds only the author and the post facts.
class ReadingContentFrame extends StatefulWidget {
  const ReadingContentFrame({super.key, required this.child});
  final Widget child;

  @override
  State<ReadingContentFrame> createState() => _ReadingContentFrameState();
}

class _ReadingContentFrameState extends State<ReadingContentFrame> {
  Widget? _supplement;
  bool _supportVisible = true;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final geometry = ReadingGeometry.compute(
            size: constraints.biggest,
            padding: readingInsets(context),
            scale: readingTextScale(context),
            wantSupport: _supportVisible && _supplement != null);
        final showSupport = geometry.showSupport;
        return ColoredBox(
          color: readingBackdrop(Theme.of(context).colorScheme),
          child: CustomMultiChildLayout(
            delegate: _ReadingLayoutDelegate(
                geometry: geometry,
                reading: true,
                showSupport: showSupport,
                hasList: false,
                detailIds: const ['body']),
            children: [
              LayoutId(
                id: 'body',
                child: ReadingPaneControls(
                  supportAvailable: geometry.supportFits && _supplement != null,
                  supportVisible: showSupport,
                  onToggleSupport: () =>
                      setState(() => _supportVisible = !_supportVisible),
                  child: ReadingBodyPane(
                    floating: geometry.floating,
                    child: NotificationListener<ReadingSupplement>(
                      onNotification: (notice) {
                        setState(() => _supplement = notice.child);
                        return true;
                      },
                      child: widget.child,
                    ),
                  ),
                ),
              ),
              if (_supplement != null)
                LayoutId(
                  id: _ReadingSlot.supplement,
                  child: Offstage(
                    offstage: !showSupport,
                    child: SingleChildScrollView(child: _supplement),
                  ),
                ),
            ],
          ),
        );
      });
}
