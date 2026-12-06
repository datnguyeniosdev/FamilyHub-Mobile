import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:design_system/design_system.dart'
    show AdaptiveLayoutContext, PhysicalEdge;
import 'package:flutter/material.dart';

/// Window size classes (same breakpoints as Material 3): phone, small tablet / foldable, tablet landscape.
/// Decided by the width the app really has, never by the device model, so iPad split view,
/// Android multi-window and foldables behave correctly.
enum WindowClass {
  compact,
  medium,
  expanded;

  static WindowClass of(double width) => width >= 840
      ? WindowClass.expanded
      : (width >= 600 ? WindowClass.medium : WindowClass.compact);

  static WindowClass ofContext(BuildContext context) =>
      of(MediaQuery.sizeOf(context).width);
}

/// Widest a reading column may be. Lists and forms stay readable on a tablet instead of stretching.
const double kContentMaxWidth = 680;

/// Centres [child] and limits its width on large screens. On a phone it changes nothing.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    required this.child,
    this.maxWidth = kContentMaxWidth,
    this.shrinkHeight = false,
    super.key,
  });
  final Widget child;
  final double maxWidth;

  /// For bars at the bottom: take only the height the child needs instead of all that is offered.
  final bool shrinkHeight;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: shrinkHeight ? 1 : null,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// The fold or hinge the OS reports (iPhone Duo style or Android foldable), if one cuts the window.
/// Only real, non-empty hinge/fold features count; a flat phone or tablet returns null.
DisplayFeature? foldOf(BuildContext context) {
  for (final f in MediaQuery.displayFeaturesOf(context)) {
    final cuts =
        f.type == DisplayFeatureType.hinge || f.type == DisplayFeatureType.fold;
    if (cuts && !f.bounds.isEmpty) return f;
  }
  return null;
}

/// Half-open with a horizontal fold (laptop / tabletop posture): top half to read, bottom half to touch.
Rect? tabletopFold(BuildContext context) {
  final f = foldOf(context);
  if (f == null || f.state != DisplayFeatureState.postureHalfOpened) {
    return null;
  }
  return f.bounds.width > f.bounds.height ? f.bounds : null;
}

/// List on the left, detail on the right, when there is room (tablet landscape). Below [minWidth] only [master] shows
/// and the caller keeps its normal "tap opens a new screen" behaviour.
/// With a vertical hinge the panes are split exactly at the hinge, so nothing is drawn over it.
class SplitView extends StatefulWidget {
  const SplitView({
    required this.master,
    required this.detail,
    this.masterWidth = 340,
    this.minWidth = 680,
    super.key,
  });
  final Widget master;
  final Widget detail;
  final double masterWidth;
  final double minWidth;

  /// True when the area is wide enough for two panes.
  static bool fits(BoxConstraints box, [double minWidth = 680]) =>
      box.maxWidth >= minWidth;

  @override
  State<SplitView> createState() => _SplitViewState();
}

class _SplitViewState extends State<SplitView> {
  double _left =
      0; // where this widget starts in the window, to place the hinge in local coordinates

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = context.findRenderObject();
      if (!mounted || box is! RenderBox || !box.attached) return;
      final x = box.localToGlobal(Offset.zero).dx;
      if (x != _left) setState(() => _left = x);
    });
    final fold = foldOf(context);
    final vertical = fold != null && fold.bounds.height >= fold.bounds.width;
    if (vertical) {
      final width = (fold.bounds.left - _left).clamp(0.0, double.infinity);
      return Row(
        children: [
          SizedBox(width: width, child: widget.master),
          SizedBox(width: fold.bounds.width),
          Expanded(child: widget.detail),
        ],
      );
    }
    return Row(
      children: [
        SizedBox(width: widget.masterWidth, child: widget.master),
        VerticalDivider(width: 1, color: Theme.of(context).dividerColor),
        Expanded(child: widget.detail),
      ],
    );
  }
}

/// `SafeArea` + [ContentWidth]: the body of most screens.
class ContentSafeArea extends StatelessWidget {
  const ContentSafeArea({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      SafeArea(child: ContentWidth(child: child));
}
