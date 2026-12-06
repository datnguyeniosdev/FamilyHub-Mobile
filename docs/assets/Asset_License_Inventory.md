# Asset licence and provenance inventory

| Asset set | Count | Source | Licence | Status |
|---|---|---|---|---|
| `packages/design_system/assets/icons/*.svg` (original set, stroke normalised 2 -> 1.75; `home_heart` removed) | 44 | authored in this repository (no third-party pack recorded) | project-owned | **provenance to be confirmed by the Product Owner** |
| `packages/design_system` fonts / platform fonts | - | system fonts | OS | ok |
| Flutter Material `Icons.*` (4 uses) | 4 | Flutter SDK | BSD / Apache-2.0 | debug and loading state only; to be removed from shipped UI |
| SF Symbols (iOS/watchOS widgets) | 4 | Apple | Apple SF Symbols licence (Apple platforms only) | to be replaced by project glyphs |
| Compose `Icons.Filled.*` (Wear OS, Glance) | 7 | Google Material | Apache-2.0 | to be replaced by project glyphs |
| Lucide v0.468.0 (new glyphs, stroke normalised to 1.75, single-colour) | 23 | lucide.dev via jsDelivr `lucide-static` | ISC (notice kept in `packages/design_system/assets/icons/LICENSE-lucide.txt`) | integrated 2026-12-05: sun, moon, briefcase, map-pin, utensils, glass-water, school, sparkles, hand-helping, circle-check, circle-alert, circle-x, timer-off, calendar-x, circle-pause, check-check, skip-forward, calendar-clock, scan-line, user-round-plus, user-round-cog, hand-heart, key-round, smartphone (24 files) plus `siren` (replaces the lifebuoy in `sos.svg`) |
| Illustrations / avatars / logo | 0 | none | - | nothing generated or licensed yet |
| Review screenshots `docs/review/screens/*` | 56 | captured from this app on the iOS Simulator | project-owned | ok |
