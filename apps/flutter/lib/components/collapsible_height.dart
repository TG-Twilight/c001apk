import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Shows at most [maxHeight] of [child] with an expand toggle when the child
/// is taller than [foldAbove] (#46, #49). The child is laid out at its natural height, so rich text
/// never sees an artificial constraint.
class CollapsibleHeight extends StatefulWidget {
  const CollapsibleHeight({
    super.key,
    required this.maxHeight,
    double? foldAbove,
    required this.child,
  }) : foldAbove = foldAbove ?? maxHeight;

  final double maxHeight;

  /// Children only slightly taller than [maxHeight] are shown whole: folding
  /// them would save less space than the toggle costs.
  final double foldAbove;
  final Widget child;

  @override
  State<CollapsibleHeight> createState() => _CollapsibleHeightState();
}

class _CollapsibleHeightState extends State<CollapsibleHeight> {
  /// Lazy lists recreate cards scrolled back into view. Reusing the measured
  /// state keeps their first frame at the final height, so the cards below do
  /// not jump while the toggle is added a frame later (#48).
  static final _memory = <Key, ({bool overflows, bool expanded})>{};
  static const _memoryLimit = 512;

  bool _expanded = false;
  bool _overflows = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.key == null ? null : _memory[widget.key];
    if (saved != null) {
      _overflows = saved.overflows;
      _expanded = saved.expanded;
    }
  }

  void _remember() {
    final key = widget.key;
    if (key == null) return;
    _memory.remove(key);
    _memory[key] = (overflows: _overflows, expanded: _expanded);
    if (_memory.length > _memoryLimit) _memory.remove(_memory.keys.first);
  }

  void _onOverflow(bool value) {
    if (value == _overflows) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && value != _overflows) {
        setState(() => _overflows = value);
        _remember();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_expanded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [widget.child, _toggle(context, '收起')],
      );
    }
    final clamped = _ClampHeight(
      maxHeight: widget.maxHeight,
      foldAbove: widget.foldAbove,
      onOverflow: _onOverflow,
      child: widget.child,
    );
    if (!_overflows) return clamped;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [.75, 1],
            colors: [Colors.black, Colors.transparent],
          ).createShader(rect),
          child: clamped,
        ),
        _toggle(context, '展开'),
      ],
    );
  }

  Widget _toggle(BuildContext context, String label) => TextButton(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: () {
          setState(() => _expanded = !_expanded);
          _remember();
        },
        child: Text(label),
      );
}

class _ClampHeight extends SingleChildRenderObjectWidget {
  const _ClampHeight({
    required this.maxHeight,
    required this.foldAbove,
    required this.onOverflow,
    required super.child,
  });

  final double maxHeight;
  final double foldAbove;
  final ValueChanged<bool> onOverflow;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderClampHeight(maxHeight, foldAbove, onOverflow);

  @override
  void updateRenderObject(
      BuildContext context, _RenderClampHeight renderObject) {
    renderObject
      ..maxHeight = maxHeight
      ..foldAbove = foldAbove
      ..onOverflow = onOverflow;
  }
}

class _RenderClampHeight extends RenderProxyBox {
  _RenderClampHeight(this._maxHeight, this._foldAbove, this.onOverflow);

  double _maxHeight;
  double _foldAbove;
  ValueChanged<bool> onOverflow;
  bool _clipped = false;

  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  set foldAbove(double value) {
    if (value == _foldAbove) return;
    _foldAbove = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints.copyWith(maxHeight: double.infinity),
        parentUsesSize: true);
    final height = child.size.height;
    _clipped = height > _foldAbove;
    size = constraints
        .constrain(Size(child.size.width, _clipped ? _maxHeight : height));
    onOverflow(_clipped);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (!_clipped) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size,
        (context, offset) => context.paintChild(child!, offset),
        oldLayer: layer as ClipRectLayer?);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      size.contains(position) &&
      super.hitTestChildren(result, position: position);
}
