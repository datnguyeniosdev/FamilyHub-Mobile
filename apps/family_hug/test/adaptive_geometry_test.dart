import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:design_system/design_system.dart' hide Text;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

DisplayFeature _feature(
  Rect r, {
  DisplayFeatureType t = DisplayFeatureType.hinge,
  DisplayFeatureState s = DisplayFeatureState.postureFlat,
}) => DisplayFeature(bounds: r, type: t, state: s);

GeometrySnapshot _snap(
  Size view, {
  List<DisplayFeature> features = const [],
  EdgeInsets safe = EdgeInsets.zero,
}) => GeometrySnapshot(
  view: view,
  safe: safe,
  reserved: ReservedRegionResolver.fromDisplayFeatures(features, view),
);

bool _hits(Iterable<Rect> panes, Iterable<ReservedArea> areas) =>
    panes.any((p) => areas.any((a) => p.overlaps(a.bounds)));

void main() {
  const duo = Size(1114, 720); // synthetic window, not a hardware claim
  final hinge = _feature(const Rect.fromLTWH(540, 0, 34, 720));

  test('phone: horizontal bar, one pane', () {
    final c = AdaptiveLayoutContext.resolve(
      _snap(
        const Size(390, 844),
        safe: const EdgeInsets.only(top: 47, bottom: 34),
      ),
    );
    expect(c.axis, BarAxis.horizontal);
    expect(c.isSinglePane, isTrue);
  });

  test(
    'a vertical hinge gives two panes and nothing inside the hinge; the bar stays horizontal',
    () {
      final c = AdaptiveLayoutContext.resolve(_snap(duo, features: [hinge]));
      expect(c.axis, BarAxis.horizontal);
      expect(c.panes, hasLength(2));
      expect(_hits(c.panes, c.snapshot.reserved), isFalse);
    },
  );

  test('safe insets are applied once, then the bar extent', () {
    final c = AdaptiveLayoutContext.resolve(
      _snap(
        const Size(400, 800),
        safe: const EdgeInsets.fromLTRB(0, 20, 0, 10),
      ),
    );
    expect(
      c.content,
      Rect.fromLTRB(
        0,
        20,
        400,
        800 - 10 - AdaptiveLayoutContext.horizontalBarExtent,
      ),
    );
  });

  test(
    'a pane that would be too small collapses to the single largest pane',
    () {
      final c = AdaptiveLayoutContext.resolve(
        _snap(duo, features: [_feature(const Rect.fromLTWH(150, 0, 20, 720))]),
      );
      expect(c.panes, hasLength(1));
      expect(_hits(c.panes, c.snapshot.reserved), isFalse);
    },
  );

  test(
    'a wide window without a hinge splits by usable width; 599 wide does not',
    () {
      expect(
        AdaptiveLayoutContext.resolve(_snap(const Size(1024, 700))).panes,
        hasLength(2),
      );
      expect(
        AdaptiveLayoutContext.resolve(_snap(const Size(599, 900))).isSinglePane,
        isTrue,
      );
    },
  );

  test(
    'a Duo-sized window with no hinge splits like a tablet; aspect ratio picks nothing special',
    () {
      final c = AdaptiveLayoutContext.resolve(_snap(const Size(951, 669)));
      expect(c.axis, BarAxis.horizontal);
      expect(c.panes, hasLength(2));
    },
  );

  test('regions outside the view are dropped and overlapping ones merged', () {
    expect(
      ReservedRegionResolver.fromDisplayFeatures([
        _feature(const Rect.fromLTWH(2000, 0, 30, 100)),
      ], duo),
      isEmpty,
    );
    final merged = ReservedRegionResolver.fromDisplayFeatures([
      _feature(const Rect.fromLTWH(540, 0, 20, 720)),
      _feature(const Rect.fromLTWH(550, 0, 30, 720)),
    ], duo);
    expect(merged, hasLength(1));
    expect(merged.single.bounds, const Rect.fromLTWH(540, 0, 40, 720));
  });

  test('half-open horizontal fold separates top from bottom', () {
    final half = AdaptiveLayoutContext.resolve(
      _snap(
        const Size(800, 800),
        features: [
          _feature(
            const Rect.fromLTWH(0, 400, 800, 20),
            t: DisplayFeatureType.fold,
            s: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      ),
    );
    expect(half.panes, hasLength(2));
    expect(_hits(half.panes, half.snapshot.reserved), isFalse);
  });

  test('camera cutout is avoided', () {
    final cam = _feature(
      const Rect.fromLTWH(150, 0, 90, 40),
      t: DisplayFeatureType.cutout,
      s: DisplayFeatureState.unknown,
    );
    final c = AdaptiveLayoutContext.resolve(
      _snap(const Size(390, 844), features: [cam]),
    );
    expect(_hits(c.panes, c.snapshot.reserved), isFalse);
  });
}
