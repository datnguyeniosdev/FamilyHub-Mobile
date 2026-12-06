# Visual asset QA report

Phase 1 (audit and registry) only. No asset or screen has been changed for this system yet, so there is no before/after to compare.

## Baseline captured
Member Home Standard/Senior/Kids and Focused Check-in (`docs/review/screens/hero-*.png`), 56 review screens (`docs/review/index.html`), Dashboard, Settings, Pairing on iPhone 18 Pro simulator.

## Findings
1. Icon weight: all 45 icons at stroke 2 (spec 1.75), one at 3.5.
2. Duplicated meaning: `pin` is used for both "arrived at work" and "arrived"; `clock` for pending, history and sleep; `repeat` for retry and syncing; `qr` for both code and scan; `check` for confirmed, saved and read.
3. Wrong meaning: sleep = clock, meal = smile, school = book, custom = pencil, SOS = lifebuoy, Settings tab = person icon.
4. Mixed families: 4 Material icons in Flutter, SF Symbols in iOS widgets/watch, Compose Material in Wear OS.
5. Dead assets: 12 of 45 icons never used; dedicated icons exist for language, sound, text size, motion but settings rows use eye/sliders.
6. Hero button: shows the house-heart for every routine; spec wants the routine's own icon.
7. No sizes tokens (10 distinct ad hoc sizes), no illustration, avatar or logo assets.
8. No emoji and no raster images in the app code (good).

## Not yet verified
Icon legibility at 16 px and at 200 % text, dark mode of new glyphs, widget tint rendering, RTL mirroring, performance of the registry. All depend on Phases 3 to 5.

## Phase 3-4 (icons) result, 2026-12-05
- 45 -> 68 SVG icons (44 original + 24 Lucide), all `stroke-width 1.75`, round caps/joins, 24 grid; `icons_test.dart` fails on any file that breaks this, on orphan files and on missing files.
- Semantic registry in code (`semantic_icons.dart`, 72 IDs mapped; unknown id -> `sparkles` fallback).
- Fixed duplicate or wrong meanings: work = briefcase, arrival = map-pin, sleep = moon, meal = utensils, school = school, custom = sparkles, expired = timer-off, scan = scan frame (not the QR icon); dashboard uses circle-check / circle-alert.
- Hero button shows the routine's own icon (`Occurrence.icon`; daily check-in = heart). The house-heart added earlier was removed (no screen used it any more).
- Size tokens `AppIconSize` added; the ad hoc sizes in screens (22, 26, 28, 36, 40, 44, 72) are NOT migrated yet.
- Still open: SOS glyph, Settings tab glyph, native widgets/watch (still SF Symbols / Compose Material), illustrations, avatars, logo, icon containers (raised/recessed) as a shared component, 12 icons now mapped in the registry but not yet used in a screen (settings rows etc.).
