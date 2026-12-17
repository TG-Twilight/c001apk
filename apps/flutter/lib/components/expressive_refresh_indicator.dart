import 'package:flutter/material.dart';

import 'expressive_loading_indicator.dart';

/// Preserve RefreshIndicatorState.show() and the existing refresh lifecycle.
class ExpressiveRefreshIndicator extends StatefulWidget {
  const ExpressiveRefreshIndicator({
    super.key,
    this.refreshKey,
    required this.onRefresh,
    required this.child,
    this.notificationPredicate = defaultScrollNotificationPredicate,
  });

  final GlobalKey<RefreshIndicatorState>? refreshKey;
  final RefreshCallback onRefresh;
  final Widget child;
  final ScrollNotificationPredicate notificationPredicate;

  @override
  State<ExpressiveRefreshIndicator> createState() =>
      _ExpressiveRefreshIndicatorState();
}

class _ExpressiveRefreshIndicatorState
    extends State<ExpressiveRefreshIndicator> {
  /// Bouncing lists resist the finger, so the SDK trigger (a sixth of the
  /// viewport) takes a drag over a third of the screen. Refresh from this
  /// overscroll instead and show the progress on the way (#51).
  static const _triggerOverscroll = 72.0;

  final _ownKey = GlobalKey<RefreshIndicatorState>();
  final _pull = ValueNotifier(0.0);
  RefreshIndicatorStatus? _status;

  GlobalKey<RefreshIndicatorState> get _key => widget.refreshKey ?? _ownKey;

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (_status != RefreshIndicatorStatus.drag ||
        notification is! ScrollUpdateNotification ||
        notification.metrics.axisDirection != AxisDirection.down ||
        !widget.notificationPredicate(notification)) {
      return false;
    }
    if (notification.dragDetails != null) {
      _pull.value =
          (-notification.metrics.pixels / _triggerOverscroll).clamp(0.0, 1.0);
    } else if (_pull.value >= 1) {
      // Released: the list is already bouncing back.
      _key.currentState?.show();
    } else {
      _pull.value = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final visible = switch (_status) {
      RefreshIndicatorStatus.armed ||
      RefreshIndicatorStatus.snap ||
      RefreshIndicatorStatus.refresh =>
        true,
      _ => false,
    };
    return Stack(children: [
      RefreshIndicator.noSpinner(
        key: _key,
        onRefresh: widget.onRefresh,
        notificationPredicate: widget.notificationPredicate,
        onStatusChange: (status) {
          if (!mounted) return;
          _pull.value = 0;
          setState(() => _status = status);
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.child,
        ),
      ),
      Positioned(
        top: 16 + MediaQuery.paddingOf(context).top,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: _pull,
              builder: (context, pull, _) => AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                child: visible || pull >= 1
                    ? _pill(context, 'refreshing',
                        const ExpressiveLoadingIndicator(size: 32))
                    : pull > 0
                        ? _pill(
                            context,
                            'pulling',
                            SizedBox.square(
                              dimension: 32,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: CircularProgressIndicator(
                                    value: pull, strokeWidth: 3),
                              ),
                            ))
                        : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _pill(BuildContext context, String key, Widget child) => Material(
        key: ValueKey(key),
        color: Theme.of(context).colorScheme.secondaryContainer,
        shape: const StadiumBorder(),
        elevation: 2,
        child: Padding(padding: const EdgeInsets.all(8), child: child),
      );
}
