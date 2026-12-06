# Icon design specification (Phase 1 baseline, pending approval)

Status: proposal. Nothing here is implemented yet. Source of truth stays the Design System (`packages/design_system`).

## Categories
A functional (outline), B action (solid silhouettes: routine, hero), C semantic (status), D illustration, E avatar, F brand.
Same semantic ID for every variant of an icon; variants differ by rendering token only (outline, filled, inverse, disabled, compact).

## Decision: one icon family
- Keep the in-repo SVG set (45 icons) as the base, so no mixed families. Normalise it to the spec: stroke 1.75, round caps/joins, 24 grid, 2 optical padding.
- Add the 39 missing/changed glyphs from **Lucide** (ISC licence, same outline language) under the same rules. Record each in `Asset_License_Inventory.md`.
- Filled variants for routine/hero/emergency icons are drawn from the same outline geometry (not unrelated glyphs).
- Native widgets/watch use the same glyph geometry exported as SF Symbol-compatible / Android vector drawables, not SF Symbols or Material icons.

## Tokens (baseline from the brief)
Sizes: inline 16, supporting 20, standard/navigation/toolbar 24, prominent/routine 32, hero 48 (Senior 56), empty state 64.
Touch target: 48 standard, 64 senior (independent of glyph size).
Colours: primary #005B55, secondary #52665D, inverse #FFFFFF, disabled #9BA8A0, success #28764F, warning #94641C, overdue #B36A18, error/emergency #C92D2D.
Containers: small 40/20/14, standard 48/24/16, large 64/32/20, senior 72/36/24 (size/glyph/radius). Styles: plain, raised, recessed, solid. Shadows are drawn by the Design System, never baked into SVG.

## Rules
- Meaning first: one symbol per action; do not use the heart for every family action; call != SOS; siren only for emergencies.
- Medication = self-reported, arrival = user-reported: no verification look (no shield/GPS pin on those).
- Status icons always come with a text label; never colour alone; overdue never implies "unsafe".
- Hero icon: filled, white, no own shadow, 48/56; state mapping: pending/pressed = routine icon, sending = loader, confirmed = check (only after the server accepts), offline = clock, failed = retry, expired = timer-off, cancelled = cancel symbol. Size never changes between states.
- Accessibility: localized labels, decorative art excluded from the screen reader, mirror only directional icons (back, forward, chevrons), widgets stay recognisable when tinted.
- Backend routine ids map to semantic IDs, never to file paths; unknown id -> fallback `routine.custom`.

## Open decisions (need Product Owner)
1. Lucide as the source for new glyphs (vs drawing all by hand).
2. Normalising existing icons from stroke 2 to 1.75 (visible, global change).
3. SOS glyph: **decided = siren** (2026-12-05).
4. Settings tab: **decided = keep the person icon** (2026-12-05).
5. Logo/app icon: none exported yet; the in-code mark is a heart in a disc. Brief says do not redesign without approval.
6. Illustration generation tool and style reference (see Illustration_Art_Direction.md).
