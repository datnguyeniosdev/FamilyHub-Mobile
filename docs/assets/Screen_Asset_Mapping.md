# Screen asset mapping (audit inventory, Phase 1)

Audit date 2026-12-05. Scope: every file that draws an icon. Source of truth for the current set: `packages/design_system/assets/icons/` (45 SVG) via `AppIcon`.
Baseline screenshots: `docs/review/screens/*.png` and `hero-*.png`. Status column: **todo** = nothing changed yet (this phase only audits).

| Screen / component | Current assets | Problem found | Proposed asset IDs | Variants needed | Status |
|---|---|---|---|---|---|
| Member Home (`home_screen.dart`) | check, phone, sos, homeHeart (hero) | Hero always shows the house-heart, not the routine's own icon; Help uses a lifebuoy | routine.* (from template), emergency.call, emergency.requestHelp | filled, inverse | todo |
| Focused Check-in (`checkin_screen.dart`) | hero button only | same as above | routine.*, status.confirmed, status.pending, status.offline, status.failed, status.expired, status.cancelled | filled, inverse | todo |
| Hero / big buttons (`check_in_button`, `emergency_button`, `hero_check_in_button`, `big_round_button`) | check, clock, homeHeart, repeat, wifiOff, x, sos, Material `more_horiz` | One Material icon mixed in the loading state; expired/notDue share `x`/`clock`; failed uses `repeat` (same as syncing) | status.*, action.retry | filled | todo |
| Tab bar (`nav_tabs.dart`, `shell.dart`) | home, calendar, clock, users, user | Settings tab uses the person icon, not a gear; history shares clock with "pending" | nav.home, nav.routines, nav.history, nav.family, nav.settings | outline, selected | todo |
| Dashboard (`admin_screens.dart`, `status_bar.dart`) | check, clock, alert, bell, phone, users, swap, chevronRight | Overdue = triangle alert, spec asks circle-alert; done uses a bare check | status.confirmed, status.pending, status.overdue | outline | todo |
| Activity / inbox (`activity_screens.dart`) | alert, bell, check, clock, eye, info, phone, sos, users | History rows have no routine icon | routine.*, status.* | compact | todo |
| Routine list/editor (`schedules_screens.dart`, `schedules.dart`) | calendar, clock, edit, heart, home, pill, pin, smile, book, repeat, sliders, trash, users, plus | Template icons: `work` and `arrival` both use the pin; `sleep` uses a clock; `meal` uses a smile; `custom` uses a pencil | routine.goodNight, routine.arrivedWork, routine.arrivedSafely, routine.meal, routine.custom | outline, filled, inverse, disabled | todo |
| Family management (`members_screens.dart`) | chevronRight, heart, phone, plus, shield, swap, trash, users | Role icon is the same shield for every role | identity.organizer, identity.caregiver, identity.member, identity.invite | outline | todo |
| Family setup / invite (`setup_screens.dart`) | alert, clock, copy, eye, heart, plus, qr, share, shield, smile, trash, user | Invite uses `qr` for code and QR | identity.pairing, identity.code, action.copy, action.share | outline | todo |
| Pairing (`pairing_screens.dart`) | alert, clock, qr | Scan button reuses the QR icon | identity.scan, identity.pairing, status.expired | outline | todo |
| Settings (`settings_screens.dart`) | bell, clock, copy, edit, eye, lock, logout, phone, pin, plus, share, shield, sliders, sos, swap, trash, users | Appearance, accessibility, text size, language, sound, motion rows reuse generic icons (sliders, eye) while dedicated icons sit unused | settings.* | outline | todo |
| Emergency (`emergency_screen.dart`) | check, phone, plus, sos | sos.svg is a lifebuoy; spec asks for a siren for SOS and a helping hand for "request help" | emergency.sos, emergency.requestHelp, emergency.call, emergency.contact | filled, solid | todo |
| Auth / welcome (`auth_screens.dart`) | alert, check, heart, sos, users | Heart used as the brand mark and as an action icon | brand assets (logo), identity.* | outline | todo |
| Offline banner (`offline_banner.dart`) | wifiOff | ok | status.offline | outline | todo |
| Mode / inbox buttons (`mode_button.dart`, `inbox_bell.dart`) | sliders, user, bell | style button shows a person icon | settings.appearance, nav.notifications | outline | todo |
| Debug panel (`debug_panel.dart`) | Material `bug_report_outlined`, `close` | Material icons; debug only | keep (not shipped, `FH_HIDE_DEBUG`) | - | exempt |
| Widgets (iOS `QuickCheckInWidget.swift`, `FamilyWidgets.swift`) | SF Symbols (`phone.fill`, `lifepreserver.fill`, ...) | Different icon family from the app; no routine icon | routine.* compact | compact, tintable | todo |
| Apple Watch (`native/watchos`) | SF Symbols | same | routine.*, status.* | compact | todo |
| Wear OS (`native/wearos`) | Compose `Icons.Filled.*` (Call, Check, Close, Favorite, Info, Refresh, Warning) | different family | routine.*, status.* | compact | todo |
| Illustrations / avatars | none in the app: `AppAvatar` draws an initial; onboarding uses an icon in a circle; no raster assets | No illustration system yet | ill.*, avatar.* | see Illustration_Art_Direction.md | todo |
| Brand | `_Mark` widget (heart in a disc) in code; default platform app icon | No exported logo, app icon or splash asset | brand.logo, brand.appIcon | SVG master | needs PO decision |

## Numbers
- 45 SVG icons, all `stroke-width="2"` (one at 3.5); spec baseline is 1.75.
- 33 distinct `AppIcon` values in use, 12 never used: baby, chevronDown, chevronLeft, filter, globe, mail, more, motion, pause, send, type, vol.
- 4 Material `Icons.*` uses (close, bug_report_outlined, more_horiz x2); 0 emoji in the app code; 0 raster images.
- Icon sizes drawn at: 16, 22 (most), 24, 26, 28, 32, 36, 40, 44, 72 (ad hoc, no tokens).
- Registry coverage (`icon-registry.json`, 84 IDs): 29 ok, 20 review, 11 adapt, 24 new.
