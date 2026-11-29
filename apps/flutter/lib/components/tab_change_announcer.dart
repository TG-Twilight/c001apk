import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Speaks the newly selected tab when a screen reader is active and the user
/// switched tabs by swiping the page. A tap on the tab is already announced by
/// the screen reader itself, so that path stays silent to avoid repeating it.
class TabChangeAnnouncer extends StatefulWidget {
  const TabChangeAnnouncer({
    super.key,
    required this.controller,
    required this.labels,
    required this.child,
  });

  final TabController controller;
  final List<String> labels;
  final Widget child;

  @override
  State<TabChangeAnnouncer> createState() => _TabChangeAnnouncerState();
}

class _TabChangeAnnouncerState extends State<TabChangeAnnouncer> {
  late int _index;
  bool _tapAnimating = false;

  @override
  void initState() {
    super.initState();
    _index = widget.controller.index;
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(TabChangeAnnouncer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
      _index = widget.controller.index;
      _tapAnimating = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final controller = widget.controller;
    // animateTo (tab tap, programmatic jumps) flags the change up front.
    if (controller.indexIsChanging) {
      _tapAnimating = true;
      return;
    }
    if (controller.index == _index) return;
    _index = controller.index;
    final fromTap = _tapAnimating;
    _tapAnimating = false;
    if (fromTap || !mounted) return;
    if (!MediaQuery.accessibleNavigationOf(context)) return;
    if (_index < 0 || _index >= widget.labels.length) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      '${widget.labels[_index]}，标签 ${_index + 1}/${widget.labels.length}',
      Directionality.of(context),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
