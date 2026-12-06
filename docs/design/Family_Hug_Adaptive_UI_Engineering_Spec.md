# Family Hug — Adaptive UI Engineering Specification
Revision 3.2 proposal | Flutter | iPhone / iPhone Duo / Android Fold

## 1. Authority and scope
Read Family_Hug_Global_Master_Spec_V3.md and Family_Hug_V3_UIUX_Redesign_Spec.md first. Preserve V3 behavior and all 28 screen IDs. Later conversation proposes Soft Tactile material and Cupertino-first navigation; this document integrates those as presentation changes only. Existing approved repository ADRs take precedence; report conflicts before editing. In particular F01 has no SOS, secondary CTA or tab bar; E01 has separate contact actions. No auth, backend, consent or subscription redesign. Standard/Senior/Kids are presentation preferences, not roles. This is an implementation specification, not tested code.

## 2. Official references and platform policy
- https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo
- https://developer.apple.com/iphone-duo/prepare/
- https://developer.apple.com/videos/play/tech-talks/111462/
- https://developer.apple.com/videos/play/tech-talks/111466/
- https://developer.apple.com/design/human-interface-guidelines/buttons
- https://docs.flutter.dev/ui/adaptive-responsive
- https://docs.flutter.dev/ui/widgets/cupertino
- https://developer.android.com/develop/ui/compose/layouts/adaptive
- https://developer.android.com/jetpack/androidx/releases/window

Apple Duo policy: outer and inner landscape use side controls; inner portrait uses horizontal controls. Split View uses the respective outer edge. Hardware edge does not mirror with RTL. Reserved regions include cameras and conditional fold area. SDK 27.1+ is the optimized build path described by Apple; audit Flutter engine and Xcode support before enabling. Flutter-drawn bars do not automatically acquire native bar behavior. Do not use private APIs or pretend a simulated layout proves hardware compatibility.

## 3. Architecture and ownership
Extend existing Design System; do not duplicate router or create device-specific feature trees. Presentation state lives above adaptive scaffold. Use LayoutBuilder for local constraints, MediaQuery for padding/viewPadding/viewInsets/textScaler/displayFeatures, and typed Pigeon bridge only for missing public native geometry. Native adapters provide data, not business logic. Use Cupertino widgets where supported; Android retains system back/predictive back and platform pickers. Custom branded controls remain Flutter.

Suggested modules: adaptive/context.dart, geometry.dart, policy.dart, pane_layout.dart, scaffold.dart, modal.dart; navigation/action_spec.dart, toolbar.dart, vertical_bar.dart, tab_bar.dart, overflow.dart; controls/button.dart, hero_checkin.dart. Use existing paths if different.

### Geometry contract
```dart
// Illustrative contract; adapt to installed SDK.
enum BarAxis { horizontal, vertical }
enum PhysicalEdge { left, right, top, bottom }
enum RegionKind { camera, fold, hinge, systemReserved, unknown }
class ReservedArea {
  final Rect bounds; // logical coordinates relative to Flutter view
  final RegionKind kind;
  final bool separates;
  final bool occludes;
  const ReservedArea(this.bounds, this.kind, this.separates, this.occludes);
}
```
Snapshot also contains view size, safe insets, keyboard insets, system bar placement, optional hardware edge, posture/availability, text scaling, direction, generation. Native events must update on resize, rotation, camera activation, multitasking and posture. Convert native coordinate space once; clip regions to view; deduplicate overlapping regions. Never infer hardware identity from aspect ratio. Unknown geometry stays unknown. Fallback to safe single-pane layout and record unsupported capability.

### Layout resolution algorithm
1. Read local constraints and latest geometry snapshot; reject stale geometry from previous window size.
2. Separate background bounds from interactive bounds. Apply system safe insets once at scaffold ownership boundary; keyboard occlusion only to relevant content. Avoid adding overlapping reserved insets twice.
3. Resolve bar axis and physical edge from supported platform metadata. For ordinary phones use horizontal; for Android wide windows choose rail if useful. For Duo use verified policy above, including Split View edge. If metadata unavailable use safe horizontal fallback, not claimed Duo optimization.
4. Reserve actual measured bar extent and system region; calculate remaining content rectangle.
5. Subtract separating/occluding regions; derive usable pane rectangles. Non-occluding folds may still require avoiding controls when posture indicates uncomfortable interaction.
6. Choose single/list-detail/arrangement using usable pane constraints and text scale. Never split just because total width exceeds a threshold.
7. Place contextual actions in their owning pane. Resolve overflow from measured action extents.
8. Render existing feature state; preserve route, selected item, draft, scroll anchor, request identity and focus. No network side effects from layout policy.

Initial app breakpoints: <360 compact-small; 360–599 compact; 600–839 medium; >=840 expanded; short height <480. These are project heuristics, not Apple classifications. Proposed list min 280, detail min 360, gutter 16–24; measure actual text and controls, fall back to single pane if insufficient. Form max width 480–560; reading width 640; never scale whole canvas.

## 4. Navigation implementation
One semantic action registry. Action descriptor: id, role, localized label, canonical icon ID, callback, enabled/loading, badge, group, priority, allowed axis, owning pane, destructive flag. Callbacks invoke existing controller/router, never new domain logic. Use CupertinoNavigationBar / CupertinoSliverNavigationBar / CupertinoNavigationBarBackButton / CupertinoButton / CupertinoTabBar for suitable horizontal layouts; custom Flutter vertical shell shares same descriptors. No raw GestureDetector-only buttons; use accessible focusable button semantics. Cupertino icons must be verified against installed package; preserve existing canonical asset registry.

| Role | Icon | Treatment | Priority |
|---|---|---|---|
| Back | backward chevron | plain/tinted | protected |
| Close | X | tinted | protected |
| Cancel | localized text | plain, horizontal | protected when editing |
| Done/Save | check or explicit label | prominent teal | protected in task |
| Add | plus | prominent or tinted | high |
| Notifications | bell + badge | tinted | high when unread |
| Edit | pencil | tinted | normal |
| Search | magnifier | tinted | normal |
| Filter | filter lines | tinted | normal |
| Settings | gear | tinted | normal |
| More | ellipsis | single overflow | reserved |
| Delete | trash + label | destructive menu/confirm | low visibility, never inaccessible |

Horizontal root: large leading title, trailing actions, no fake Back; nested: inline title and Back; modal: Close/Cancel and Save/Done. Vertical: system region first, Back/Close then prominent action, then grouped toolbar actions; tab destinations bottom-aligned. Keep text-only and wide segmented controls horizontal within content. Keep list-local actions above list when side bar belongs to detail. Do not render fake status bar/Dynamic Island. Use one overflow menu; preserve action labels, disabled states, grouping and badges. Measure available axis extent; reserve protected actions and overflow trigger; move low-priority groups first, then individual actions if needed. Navigation-focused views preserve tabs; task-focused views prioritize task toolbar. If protected actions cannot fit, use accessible horizontal/pane-local fallback, not clipped buttons. RTL mirrors directional glyphs but not hardware-fixed edge.

Tabs Home/Routines/Family/Settings retain stable destination IDs and nested stacks; Inbox header entry. Member experience remains simplified. Android fold may use leading rail or sidebar; not required to copy Duo hardware edge. Use existing router (GoRouter if present), stable keys and restoration. Back closes modal first, then detail/route according to existing policy; Android predictive back must be tested. No duplicate Navigator stacks or duplicated semantic actions.

## 5. Component tokens and states
Preserve V3.1 palette: primary #005B55, background #F4F8F2, surface #F8F8F6, sage #DCECE0, ink #202B28, secondary #52665D, success #28764F, emergency #C92D2D. Use existing approved dark tokens; validate contrast. Navigation lighter than product tactile surfaces; no mandatory glass. Optional translucency requires opaque fallback. Standard touch >=48, Senior >=64; iOS minimum 44pt, Android 48dp. Toolbar glyph 22–24 / Senior 28; visual circle 40–44 with independent hit target. Primary height min 60–64 / Senior 72–88 per V3.1; secondary min 48/64. Body 17–18 / 22–26, supporting 15–16 / 18–20. Large navigation title 34 proposed; inline 17 semibold, grows with text. Insets 20 / 20–24. All dimensions logical units, min not fixed. Use system text scaling, no global clamp or FittedBox for critical labels.

Hero: raised outer base, recessed ring, dark teal face, depth #003D36, white canonical icon. V3.1 target 220 standard, 240–280 senior; optional max 288 on larger pane after review. Compute size from pane width minus clearance and measured header/status/action height. If insufficient, scroll or switch to accessible rounded rectangle, never shrink critical text. E01 includes Call/SOS separately; F01 has exactly one check-in CTA, no SOS or secondary CTA. Keep state anchor stable; pending/sending/confirmed/offline/failed/not due/expired/cancelled. Server acceptance only for success. No automatic navigation, no duplicate submissions. Haptic success only after ack; reduced motion disables decorative compression.

Buttons default/pressed/focused/disabled/loading/selected as applicable. Immediate feedback; loading preserves layout; semantics announce once. Icon-only controls have localized labels; Senior uses visible text when unfamiliar. WCAG AA targets 4.5:1 normal text, 3:1 qualifying large text and essential non-text controls. Do not rely on shadows/color alone.

## 6. Screen adaptation matrix (all 28 V3.1 IDs)
Compact means single pane; wide means only when usable geometry allows. All existing state and permission rules remain.

| ID | Compact | Wide / fold | Navigation / actions |
|---|---|---|---|
| A01 Splash | centered logo/progress | centered usable region | no bars; retry on error |
| A02 Welcome | illustration + choices | illustration beside constrained copy | two existing entry choices |
| B01 Auth | scroll form | constrained form, optional art | Back; keyboard-aware Continue |
| B02 Recovery | code form | centered form | Back; resend/continue |
| C01 Create/join | option list | two options if readable | existing entry actions |
| C02 Create family | form | constrained form | Back/Close; Create |
| C03 Invite/join | QR or code flow | QR and instructions separate panes | Share/Join; camera reserved region updates |
| D01 Dashboard | exception-first list | summary/list + selected detail | family switch, Inbox, tabs |
| D02 Member status | detail | detail pane | Back if standalone; Remind/Call by state |
| E01 Member Home | single dominant action | centered active pane, optional context | settings; separate Call/SOS |
| F01 Focused check-in | single CTA | single focused pane | Back only; no tabs/SOS/secondary CTA |
| G01 Family | list | list-detail | group switch, Add, tabs |
| G02 Profile | detail | selected member pane | Manage if authorized |
| G03 Manage member | form | pane-local editor | Save; protected remove |
| H01 Routine list | list/filter | list-detail | Add/filter, tabs |
| H02 Routine editor | scroll form | constrained editor + preview if useful | Cancel/Save, unsaved guard |
| H03 Routine detail | detail | selected routine pane | Edit, pause/resume, delete confirm |
| I01 Inbox | date groups | list-detail | Back; unread filter |
| I02 Notification | detail | selected item pane | context CTA only if valid |
| J01 Emergency access | contact list | constrained contact pane | Call vs Request help distinct |
| J02 SOS | protected activation | one usable pane | cancel/fallback call; no false assurance |
| J03 Incoming SOS | detail | pane-local detail | acknowledge/call/resolve by permission |
| K01 Timeline | filter/list | list-detail | filter; no ranking |
| K02 Event detail | detail | selected event pane | Back/context link |
| L01 Settings | grouped rows | category/detail | tabs; no unnecessary toolbar |
| L02 Accessibility | options/preview | options beside preview | Apply/Save per existing flow |
| L03 Notifications/contacts | form/list | constrained sections | Save/system settings |
| L04 Privacy/security | grouped actions | constrained detail | protected destructive confirmations |

For list-detail, selection is state independent of pane count. Collapse to selected detail when appropriate; expand restores list selection without pushing duplicate route. No new product features. Sheets: compact bottom sheet, wide constrained pane-local dialog/popover, anchor to initiating control, avoid hinge; preserve draft and restore focus. Keyboard-aware CTA must not obscure content. Date/time pickers remain platform appropriate. QR preview preserves aspect ratio and handles camera region changes.

## 7. Native widgets and notifications
Do not migrate WidgetKit/App Intents or Android Glance to Flutter-rendered app controls. Preserve five widget types and existing contracts. Test resizing, stale state, lock screen privacy, revocation and fallback deep links. Do not claim immediate widget refresh. Native widget actions must not depend on Flutter engine. Notification deep links restore correct occurrence after auth; expired/revoked actions remain blocked.

## 8. Test matrix and quality gates
Synthetic windows: 320x568, 360x640, 390x844, 440x956, 320x800, 600x840, 840x900, 1024x1366, 844x390. Add synthetic vertical/horizontal separating regions, non-occluding fold, asymmetric camera region, left/right system edge, dynamic reserved region, keyboard, split window. These are not hardware dimensions. Actual Device Hub/Xcode and Android emulator/device tests required for hardware claims. Test all 28 screens in compact and expanded; core E01/F01/D01/H02/J02 in all three themes and posture variants; EN/VI, RTL, largest supported text, VoiceOver/TalkBack, reduced motion, dark if approved. Capture before/after and golden tests. Geometry unit tests: no interactive rect intersects occluded region; no double inset; bar overflow keeps protected actions; RTL fixed edge; fallback when pane too small. Integration: fold during sending, draft edit, modal, deep link, keyboard, tab history; no duplicate requests, no false success, no accidental SOS. Measure frame timings on representative hardware; report actual numbers not invented targets. Accessibility manual checks cannot be replaced by goldens.

## 9. Execution and sync protocol for Codex
1. Verify repository identity (Family Hug/Family Hub), git status, AGENTS.md, SDKs, existing specs and router. Do not overwrite dirty files. Record exact paths and versions.
2. Copy this spec to existing docs/design location; link from existing AGENTS.md without replacing unrelated rules. Record ADR for platform capability and navigation policy. No production deployment.
3. Audit all routes/components; produce inventory mapping 28 IDs to actual paths, including missing screens. Resolve spec conflicts with PO; do not invent missing behavior.
4. Implement geometry resolver and synthetic tests; native adapter capability probe where needed. Build component showcase horizontal/vertical, overflow, large text, states.
5. Convert E01/F01/D01/H02/J02 first; capture screenshots and review before mass migration. Then convert remaining screens and all sheets/controls.
6. Run formatter, flutter analyze, unit/widget/golden/integration tests using repository commands. Test actual SDK/emulators where available. Do not regenerate goldens blindly.
7. Deliver changed files, ADR, screen matrix, screenshots, test logs, unsupported capabilities, regressions and remaining work. Do not claim sync, device support or tests without evidence.

Definition of done: one shared semantic navigation model, no clipped critical controls, no inaccessible actions, no hinge overlap, state continuity, no business logic changes, accessible controls, actual evidence. Unknown hardware capability is a release blocker for claiming full support, not a reason to fabricate APIs.
