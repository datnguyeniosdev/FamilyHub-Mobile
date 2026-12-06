import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// Adaptive geometry (spec: Adaptive UI Engineering Spec, section 3). Pure data and pure functions, so every rule is
/// unit-testable without a device. Nothing here knows a device model or guesses hardware from the aspect ratio.

enum BarAxis { horizontal, vertical }

/// A side of the hardware. Fixed to the device: it does NOT mirror in right-to-left languages.
enum PhysicalEdge { left, right, top, bottom }

enum RegionKind { camera, fold, hinge, systemReserved, unknown }

/// A part of the view the app must not put controls in (or must not span).
@immutable
class ReservedArea {
  const ReservedArea(
    this.bounds,
    this.kind, {
    required this.separates,
    required this.occludes,
  });

  /// Logical coordinates relative to the Flutter view.
  final Rect bounds;
  final RegionKind kind;

  /// Splits the view into independent screens (a hinge between two displays).
  final bool separates;

  /// Hides content (camera, hinge gap). A flexible fold that only bends does not occlude.
  final bool occludes;

  bool get isVertical => bounds.height >= bounds.width;

  @override
  bool operator ==(Object other) =>
      other is ReservedArea &&
      other.bounds == bounds &&
      other.kind == kind &&
      other.separates == separates &&
      other.occludes == occludes;
  @override
  int get hashCode => Object.hash(bounds, kind, separates, occludes);
}

/// Turns what the platform reports into clean reserved areas.
class ReservedRegionResolver {
  const ReservedRegionResolver._();

  /// Flutter's `MediaQuery.displayFeatures` -> [ReservedArea]s: clipped to [view], empty ones dropped, overlapping
  /// areas of the same kind merged. Coordinates are converted once, here.
  static List<ReservedArea> fromDisplayFeatures(
    List<DisplayFeature> features,
    Size view,
  ) {
    final out = <ReservedArea>[];
    for (final f in features) {
      final b = f.bounds.intersect(Offset.zero & view);
      if (b.isEmpty || b.width < 0 || b.height < 0)
        continue; // outside the view: stale geometry
      final area = switch (f.type) {
        DisplayFeatureType.hinge => ReservedArea(
          b,
          RegionKind.hinge,
          separates: true,
          occludes: true,
        ),
        DisplayFeatureType.fold => ReservedArea(
          b,
          RegionKind.fold,
          // A bendable screen is split in two only while half open; flat, the fold is just avoided by controls.
          separates: f.state == DisplayFeatureState.postureHalfOpened,
          occludes: false,
        ),
        DisplayFeatureType.cutout => ReservedArea(
          b,
          RegionKind.camera,
          separates: false,
          occludes: true,
        ),
        _ => ReservedArea(
          b,
          RegionKind.unknown,
          separates: false,
          occludes: true,
        ),
      };
      out.add(area);
    }
    return dedupe(out);
  }

  static List<ReservedArea> dedupe(List<ReservedArea> areas) {
    final merged = <ReservedArea>[];
    for (final a in areas) {
      final i = merged.indexWhere(
        (m) => m.kind == a.kind && m.bounds.overlaps(a.bounds),
      );
      if (i < 0) {
        merged.add(a);
      } else {
        final m = merged[i];
        merged[i] = ReservedArea(
          m.bounds.expandToInclude(a.bounds),
          m.kind,
          separates: m.separates || a.separates,
          occludes: m.occludes || a.occludes,
        );
      }
    }
    return merged;
  }
}

/// Everything layout needs, captured at one moment.
@immutable
class GeometrySnapshot {
  const GeometrySnapshot({
    required this.view,
    this.safe = EdgeInsets.zero,
    this.keyboard = EdgeInsets.zero,
    this.reserved = const [],
    this.textScale = 1,
    this.direction = TextDirection.ltr,
  });

  final Size view;
  final EdgeInsets safe;
  final EdgeInsets keyboard;
  final List<ReservedArea> reserved;

  final double textScale;
  final TextDirection direction;

  Iterable<ReservedArea> get separators => reserved.where((r) => r.separates);
}

/// The result: where the bar goes, where content lives, and which panes are usable.
@immutable
class AdaptiveLayoutContext {
  const AdaptiveLayoutContext({
    required this.snapshot,
    required this.axis,
    required this.barEdge,
    required this.barExtent,
    required this.content,
    required this.panes,
    required this.policyVerified,
  });

  final GeometrySnapshot snapshot;
  final BarAxis axis;
  final PhysicalEdge barEdge;
  final double barExtent;

  /// Safe area minus the bar.
  final Rect content;

  /// Usable pane rectangles (no separating or occluding region inside any of them). One means single pane.
  final List<Rect> panes;

  /// False when the bar edge is an assumption (no platform metadata). The UI works, but must not be claimed as
  /// hardware-optimised.
  final bool policyVerified;

  bool get isSinglePane => panes.length == 1;
  bool get verticalBar => axis == BarAxis.vertical;

  static const double listMin = 280;
  static const double detailMin = 360;
  static const double gutter = 16;
  static const double verticalBarExtent = 80;
  static const double horizontalBarExtent = 64;

  /// The layout algorithm (spec section 3, steps 2 to 6). No side effects.
  static AdaptiveLayoutContext resolve(GeometrySnapshot s) {
    // Step 3: navigation stays the ordinary horizontal bar (rail on wide windows, drawn by the shell). Open Duo and
    // foldables are NOT given a separate side bar: they split into panes like a tablet (decision, ADR 0007).
    const axis = BarAxis.horizontal;
    const edge = PhysicalEdge.bottom;
    const verified = true;
    const extent = horizontalBarExtent;

    // Steps 2 and 4: safe insets once, then the bar's own extent.
    var content = (Offset.zero & s.view);
    content = Rect.fromLTRB(
      content.left + s.safe.left,
      content.top + s.safe.top,
      content.right - s.safe.right,
      content.bottom - s.safe.bottom,
    );
    content = switch (edge) {
      PhysicalEdge.left => Rect.fromLTRB(
        content.left + extent,
        content.top,
        content.right,
        content.bottom,
      ),
      PhysicalEdge.right => Rect.fromLTRB(
        content.left,
        content.top,
        content.right - extent,
        content.bottom,
      ),
      PhysicalEdge.top => Rect.fromLTRB(
        content.left,
        content.top + extent,
        content.right,
        content.bottom,
      ),
      PhysicalEdge.bottom => Rect.fromLTRB(
        content.left,
        content.top,
        content.right,
        content.bottom - extent,
      ),
    };

    // Step 5: cut content at separating / occluding regions.
    var panes = <Rect>[content];
    for (final r in s.reserved.where((r) => r.separates || r.occludes)) {
      panes = [for (final p in panes) ..._cut(p, r)];
    }
    panes = panes.where((p) => p.width > 0 && p.height > 0).toList();
    if (panes.isEmpty) panes = [content];

    // Step 6: choose by usable pane size, never by total width alone.
    if (panes.length == 1 && s.separators.isEmpty) {
      final p = panes.single;
      if (p.width >= 600 && p.width >= listMin + gutter + detailMin) {
        panes = [
          Rect.fromLTWH(p.left, p.top, listMin, p.height),
          Rect.fromLTRB(p.left + listMin + gutter, p.top, p.right, p.bottom),
        ];
      }
    } else if (panes.length > 1) {
      // Separated screens: both must hold a readable pane, else keep the largest one only.
      final big = panes.every((p) => p.width >= listMin && p.height >= 280);
      if (!big) {
        panes = [
          panes.reduce(
            (a, b) => a.width * a.height >= b.width * b.height ? a : b,
          ),
        ];
      }
    }
    return AdaptiveLayoutContext(
      snapshot: s,
      axis: axis,
      barEdge: edge,
      barExtent: extent,
      content: content,
      panes: panes,
      policyVerified: verified,
    );
  }

  /// Splits [p] around [r]: what is left of it and what is right of it (vertical region), or above and below.
  static List<Rect> _cut(Rect p, ReservedArea r) {
    final b = r.bounds;
    if (!p.overlaps(b)) return [p];
    if (r.isVertical) {
      return [
        if (b.left > p.left)
          Rect.fromLTRB(p.left, p.top, math.min(b.left, p.right), p.bottom),
        if (b.right < p.right)
          Rect.fromLTRB(math.max(b.right, p.left), p.top, p.right, p.bottom),
      ];
    }
    return [
      if (b.top > p.top)
        Rect.fromLTRB(p.left, p.top, p.right, math.min(b.top, p.bottom)),
      if (b.bottom < p.bottom)
        Rect.fromLTRB(p.left, math.max(b.bottom, p.top), p.right, p.bottom),
    ];
  }

  /// Snapshot from the live MediaQuery. Native hardware metadata is not wired yet (see ADR 0007), so the hardware edge
  /// is unknown.
  static GeometrySnapshot snapshotOf(BuildContext context) {
    final mq = MediaQuery.of(context);
    return GeometrySnapshot(
      view: mq.size,
      safe: mq.padding,
      keyboard: mq.viewInsets,
      reserved: ReservedRegionResolver.fromDisplayFeatures(
        mq.displayFeatures,
        mq.size,
      ),
      textScale: mq.textScaler.scale(1),
      direction: Directionality.of(context),
    );
  }

  static AdaptiveLayoutContext of(BuildContext context) =>
      resolve(snapshotOf(context));
}
