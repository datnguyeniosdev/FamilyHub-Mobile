# Spec V3 -> app mapping

Source: `Family_Hug_Global_Master_Spec_V3.md` (proposed baseline, not yet approved by the PO).
V2 had 48 screens and all still exist. V3 groups them into 28 main screens; this table says where each lives.
Status: Done = in the app and tested, Partial = some of the spec, Open = not built (reason given).

| V3 | Screen | App route | Status |
|---|---|---|---|
| A01/A02 | Splash, Welcome | `/splash`, `/onboarding`, `/auth/welcome` | Done |
| B01/B02 | Sign in / Register, Recovery | `/auth/*` | Done |
| C01-C03 | Create or join, Invite | `/family/setup/*` | Done |
| D01 | Dashboard | `/` (admin) | Partial: see "Dashboard" below |
| D02 | Member status detail | `/admin/member/:id` | Done |
| E01 | Member Home | `/` (member) | Done |
| F01 | Focused check-in | `/checkin/:id` | Done: all 8 F06 states |
| G01-G03 | Family list, profile, manage | `/admin/members/*` | Partial: roles are admin/member only |
| H01-H03 | Routines | `/schedules/*` | Partial: see "Pause" |
| I01/I02 | Inbox, detail | `/inbox`, `/inbox/:id` | Done |
| J01 | Emergency access | `/emergency` (also Cài đặt > Trợ giúp khẩn cấp) | Done: Gọi 115, call relatives, one-tap help |
| J02-J03 | SOS interaction, incoming SOS | Home buttons, `/emergency`, `/sos/incoming/:id` | Partial: timeout + Fibonacci retry instead of a confirm/countdown (your decision) |
| K01/K02 | Timeline, event | `/history`, `/history/event/:id` | Done |
| L01-L04 | Settings | `/profile`, `/settings/*` | Partial |

## Changed for V3

- **Navigation.** Caregiver tabs: Trang chủ / Lịch / Gia đình / Cài đặt. Member tabs: Trang chủ / Lịch sử / Cài đặt.
  The inbox moved to a bell in the Home header (with unread badge). Senior and Kids still have no tab bar.
- **Focused check-in (F01).** `/checkin/:id` is a real screen again: question, one 240 button, status line, recipients.
  No tab bar, no SOS. The button keeps its place; only label, colour and icon change. States: pending, sending,
  confirmed, queued (offline), failed, already confirmed, not due yet, expired. Deep links open it.
  Demo ids: `oc-demo` (pending), `oc-early` (not due), `oc-old` (expired), `oc-done` (already confirmed).
- **Honest labels.** Home used to say "Đã xác nhận" for queued/failed/expired. One `label`/`sublabel` per state now.

- **SOS (F11).** Still one tap, sent at once, no confirm. Each attempt has a 5 s timeout. A failed attempt retries by
  itself after 1, 2, 3, 5 s (Fibonacci, `sosFibonacciBackoff`), shown as "Thử lại lần n". Taps during that time are
  ignored (debounce). After the last retry it stops and says to call directly; it never sends a stale SOS later.

- **Templates (F03).** 8 fixed kinds (health, medicine, school, home, meal, work, sleep, arrival) + custom.
- **Notification style (F09).** Peace of Mind (default) or Stay Connected, chosen at onboarding (adults) and per person
  in notification settings. `NotificationKind.confirmed` only passes in Stay Connected. SOS always passes.
- **Pause (F13).** On a schedule: pause today, 7 days, skip next, resume. Paused = no reminder, never overdue.
  Date pauses end by themselves. Not yet: vacation date range picker, school-holiday presets.
- **Dashboard (F08).** "Cần chú ý" cards with Gọi and Nhắc in place, "Cập nhật lúc hh:mm".
- **Quick check-in (F07).** Removed from Home on request (Home shows only what is needed to act). The history event kind
  `quickConfirmed` and `ActivityController.recordQuick` remain for a future widget; no screen uses them now.
- **Privacy (L04).** Transfer admin (confirm, new admin set first), export my data (JSON to clipboard),
  leaving is blocked for the last admin.

- **Roles (F02).** Owner (`admin`, shown as "Chủ nhóm"), Caregiver, Guardian, Viewer, Member. Rules live in one place,
  `UserRolePermissions` in `session.dart`, and the router guard uses them:
  | | Owner | Caregiver | Guardian | Viewer | Member |
  |---|---|---|---|---|---|
  | Dashboard, history, overdue | yes | yes | yes | yes | no |
  | Remind, create/edit routines | yes | yes | yes | no | no |
  | Add members, edit a child's style and notifications | yes | no | yes | no | no |
  | Change roles, remove members, transfer owner | yes | no | no | no | no |
  Demo logins (password `familyhug`): `ha@` Owner, `cham@` Caregiver, `giamho@` Guardian, `xem@` Viewer, `ba@` Member,
  all `@familyhug.vn`. **These checks are client-side only: the server must repeat them (spec F02).**
- **English (F-i18n).** Settings > Accessibility > Ngôn ngữ. Every visible string goes through one `Text` in the design
  system and `tr()` (`shared/tr.dart`, dictionary `shared/en.dart`). Missing text falls back to Vietnamese.
  Dates keep the local format. Not translated: demo people's names, server messages (none yet).
- **Dark mode (spec section 7).** Settings > Accessibility > Giao diện: system / light / dark. Own tokens
  (`AppTokens.asDark`), Senior stays higher contrast. Contrast AA 4.5:1 is tested for text, secondary text, accent and
  error colours in all 3 styles x light/dark (`dark_contrast_test.dart`). Not yet reviewed by eye or by a designer.
- **Pause (F13).** Also: this weekend, summer break (1 Jun - 31 Aug), any date range (booked ahead too).

## UI/UX redesign V3.1 (Family_Hug_V3_UIUX_Redesign_Spec.md)

- **Tokens.** Standard: display 32, title 24, body 17, primary height 60, check-in 220. Senior: display 40, title 30,
  body 22, primary height 76, touch rows 88, check-in 260. Kids: body 19, check-in 240. Page ink `#202B28`, surface
  `#F8F8F6`. Dark palette is the spec's (`#101C19` page, `#1A2924` surface, `#91D5C5` primary, `#FFB4AB` emergency,
  `#40584D` border); Senior dark is a notch stronger. Contrast AA is tested for all 3 styles in light and dark.
- **Flat style.** No gradients, domes or heavy shadows: solid teal buttons, cards with a hairline border, check-in
  and SOS are solid circles with one soft ring. Weights are 400/500/600/700 only (was 800/900).
  Dark emergency and check-in buttons use their own foreground/background pairs (never white on pale red).
- **Big text.** From 1.3x text scale the round check-in button becomes a rounded rectangle so words are never cut.
- **F01.** Question, a 72 icon (only when there is room), the button at the token size, status line, recipients.
- **D01.** Summary as text ("2 / 5 lượt xác nhận hôm nay" = check-ins, not people), then Cần chú ý, activity today
  (3 latest + link), next routines, member list. The four colour stat tiles are gone.
- **G01.** Family switch in the header. **H01.** Filter all / running / paused.
- **H02.** One editor replaces the 4-step wizard: people, template, time, repeat, preview ("nothing is sent"),
  Advanced sheet (reminder, overdue, notify admins, timezone note), sticky Save, asks before discarding changes.
  Routes: `/schedules/new`, `/schedules/:id/edit`.
- **Kept on purpose.** Call and Need help stay on Home as one tap in place (your earlier decision), so J01 is not a
  separate screen; SOS keeps timeout + Fibonacci retry instead of a countdown.
- **Not done.** Clay illustrations, logo and the asset manifest (need the art pipeline); Figma file and tokens JSON
  export; skeleton loading; the offline banner and session-expired sheet; pending-invites list in G01.

## Checklist audit follow-ups

- **Quick Check-in widget (W01).** All states (pending, waiting, confirmed, failed, not due, expired, none, stale, locked)
  on iOS and Android. The old widget marked itself "confirmed" on tap with no server answer; that was a false success
  and is gone: a tap now leaves the id for the app, which confirms with the normal use case and publishes the real
  result (`WidgetPublisher.takePendingConfirm`). Overview widgets mark data older than 15 minutes as stale.
- **Offline banner** on Home: waiting check-in, failed check-in, failed Help. Facts only, disappears when accepted.
- **Home Standard** no longer shows "Đã xác nhận" for waiting/failed/expired, and uses the same occurrence as Senior/Kids.
- `docs/design-tokens.json` is generated from code and guarded by a test.

## Home: one layout for every style (spec F05)

`_MemberHome` is the only member Home. Order: header (avatar, greeting, style, inbox) -> offline banner -> question
-> check-in button -> Call/Help zone. The style changes sizes (tokens) and how the zone is drawn, not the structure:
Standard shows a compact Call button beside Help in the same row (the floating button was removed: it covered the content and the tab bar) and nothing else below (no next-routine or quick-report sections: the Home shows only what is needed to act); Senior has two
bars; Kids has two cards. The check-in button shrinks to leave Call and Help on screen (tests at 667/750/874 pt;
Kids on 667 pt still scrolls). Home Standard's old hard-coded "Tiếp theo" card was fake data; it now reads the
person's real next routine.

## Dashboard concept v3 (approved)

D01 is one glanceable screen, same meaning on every platform:
`2 / 5 hoàn thành` + ONE status line (a bar split done / waiting / overdue, each with count + icon) + the overdue
people, **most overdue first**, each with level (nhẹ < 30 min, vừa 30-60, nặng > 60) and how long ("2 giờ 10").
No action buttons on it: tap a person for the detail (Call, Remind, history), tap a part of the line for its list
(`/admin/pending?f=overdue|pending|done`). Tablet landscape and desktop show the detail beside the overview.
Same line on the watch (`family.total`, `family.worst` in `docs/watch-protocol.md`). Viewer, Admin, Caregiver and
Guardian share it AND the same navigation and header (tab bar, style button, family switch, inbox): a viewer only
differs in what it may change (Remind and create/add/role screens are locked). The earlier viewer-only header menu
was removed on request. Home screen widgets still show the old counts.
Demo data has two overdue people (Bé Bin 2 giờ 10, Khoa 45 phút) so the ordering is visible.

## Sign-in with a code (one tap, one device)

Admin (or guardian) opens a person > "Mã đăng nhập" (`/admin/members/:id/pair`): a QR + 6 digits, single use, 5 minutes.
The person taps "Đăng nhập bằng mã" on Welcome (`/auth/code`), types the 6 digits, sees "Đăng nhập là <tên>" and taps once.
Role and style come from the account the admin made; the code grants nothing by itself. One device per account:
signing in on a new device signs the old one out (checked when the app returns to the foreground, `deviceGuardProvider`),
and the admin can sign a person out everywhere. Code: `features/pairing/`, tests: `test/pairing_test.dart`.
**Demo only:** `PairingRepository` stands in for the server, codes live in memory (only valid on the same run), and there
is no QR scanner or "nearby" transport yet (QR/PIN is the cross-platform baseline; nearby is an optional layer).
The server must own codes, hashing, rate limits, the device registry, push-revoke and the audit log.

## Buttons and icons (family look)

- **Hero check-in button** (`HeroCheckInButton`, Member Home + Focused Check-in): five layers lit from the upper left: soft raised base, recessed inner ring, physical depth (7 pt side), matte face (gradient from the state colour, contrast >= 4.5:1 kept), white icon and text. Outer 264 (Standard, Kids) / 288 (Senior), shrinks on small screens; rounded rectangle at 1.3x text. Press: face sinks 5 pt, outer shadow shrinks, haptic if enabled (Settings); the base never moves. Same size in every state. Screenshots: `docs/review/screens/hero-*.png`. Not yet applied to other screens (review first).
- **SOS big round button**: one soft gradient from the state colour (lighter top-left, deeper bottom-right). No ring,
  no thick edge, no hard shadow. Check-in icon is a house with a heart (`AppIcon.homeHeart`).
- **Depth hierarchy** (approved): primary = dark and deep (hero check-in, `AppButton` primary with a darker side that sinks 3 pt
  when pressed); secondary = lightly raised neutral surface (`AppButton` secondary, `QuietAction` Call = green, Help = red,
  only the label/icon carry colour); selected/pressed = pushed in (`AppTokens.inset`, selected tab); information card = very low
  raise (`AppCard`, `AppTokens.soft(0.35)`); background flat `#F0F3EB`. Senior keeps a 1.5 px edge (`AppTokens.edge`) so shadows are
  never the only cue.
- **Tab bar** (phone, Standard): floating pill in the bottom slot (never over content), selected tab pushed in.
- **Setting rows** put the icon in a 40 px sage tile.

## Not built yet (needs a decision or a backend)

- Server-side permission checks, retention, export from the server, legal review (spec sections 10-11).
- Real push (FCM/APNs), real overdue detection, real "delivered" receipts: need the backend.
- School-holiday presets are only the summer break. Tết and regional calendars need data from the PO.
- Voice feedback (P1), Watch/Wear OS, tablet/web (P2).
- Art assets (3D/clay illustrations) and the asset manifest (spec section 9): need the art pipeline.
