# Screen catalog (48) and status

All 48 screens exist in Flutter and run on in-memory demo data. Nothing talks to a server yet: swap the adapters in
`apps/family_hug/lib/app/providers.dart` when the backend is ready.

| Group | IDs | Where | Notes |
|---|---|---|---|
| Onboarding / auth | A01-A04, B01-B04 | `features/auth` | Demo login `ha@familyhug.vn` / `familyhug`. Reset gives the same answer for every account. |
| Family setup | C01-C05 | `features/family_setup` | Demo codes: `NGUYEN24` valid, `HETHAN01` expired. Share = copy (no share sheet yet). |
| Admin | D01-D04 | `features/family` | Admin-only routes `/admin/*`. |
| Member homes | E01, E02, E03 | `features/home` | Standard has tab bar; Senior and Kids have none. |
| One-tap check-in | F01 | Home button | No separate screen. 7 states in place. |
| Members | G01-G05 | `features/members` | Last admin cannot be demoted or removed. |
| Schedules | H01-H06 | `features/schedules` | Wizard H02-H05, edit and delete with undo. |
| Inbox | I01-I03 | `features/activity` | Overdue alert has one-tap call and remind. |
| Emergency | J01-J03, J04 | Home button, `features/activity` | Send is one tap in place. J04 receive with receipts. |
| History | K01-K03 | `features/activity` | Server time only. |
| Profile / settings | L01-L06 | `features/settings` | Text size and reduced motion apply app-wide. |
| Widgets | W01-W05 | `native/` + `features/widgets` | Flutter side publishes and is tested. Swift (type-checked) and Kotlin templates are not yet added to Xcode or Gradle. |
| Notifications | N01, N02 | `native_services` | Local reminders with a confirm action. Remote push (FCM/APNs) needs a backend and your Firebase/Apple setup. |
