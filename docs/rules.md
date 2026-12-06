# Project rules (read before changing any screen)

## R1. An action changes state in place. It does not change screen.

The user taps a button to *do* something. The result appears **on the same screen, on the same button**.
Prefer changing the state of the action over navigating anywhere.

**In place, always (no new screen, no dialog, no success page, no auto-advance):**
check-in (confirm), Help (SOS), Remind, Acknowledge ("Tôi đã nhận tin"), pause / resume / skip a routine,
quick report, switch style, mark read, copy / share. Call opens the OS dialer, which is the system's job,
and never claims the call connected.

**What "in place" means in code**
- The button keeps its position and size; only label, colour, icon and a status line change.
- States are honest and come from the real result: sending -> confirmed / waiting / failed. Success is shown only
  after the server accepted it. Waiting or failed is never drawn as success.
- Repeat taps while sending are ignored (single-flight). A retry uses the same id (idempotent).
- Destructive actions (delete, leave family, transfer admin) may use a native confirm dialog, then also finish in place
  with an Undo snackbar where possible.

**Navigation is allowed only to:**
1. *Browse*: tab roots, list -> detail (on a tablet the detail opens in the right pane, not a new route).
2. *Edit* something with several fields (routine editor, profile, contacts), with a sticky Save.
3. *Set up* (onboarding, create / join family) - a flow, not an action.
4. *Entry points from outside the app*: notification tap, widget fallback, deep link, watch. The focused check-in
   screen (`/checkin/:id`) exists only for these. **Do not link to it from Home or from any action.**

**Do not add:** "open full screen", "view details" or "open to confirm" links next to an action; a second screen that
repeats an action already on the screen you are on; a success screen; a redirect after an action.

**Before you add a button, ask:** does it *do* something? -> make it in-place. Does it *show* something? -> then it may
navigate (browse). If both, split it into two controls.

## R2. Honest states (never fake success)
Widget, watch, notification and app show the same real state. "Confirmed" only from the server. Offline = waiting.
SOS is never queued or replayed later. Stale data says it is stale.

## R3. One layout, three styles
Standard / Senior / Kids share structure and components; style changes sizes (tokens) and how a zone is drawn.
Style never changes permissions. Role never changes the look.

## R4. Guards in the test suite
- `quick_checkin_test.dart` "RULE in-place actions on Home": path never changes after confirm, Help, quick report.
- `one_tap_test.dart`, `checkin_focused_test.dart`, `emergency_test.dart`, `checklist_test.dart`: one tap, in place, offline never shows success.
- A new action without an in-place test should not be merged.
