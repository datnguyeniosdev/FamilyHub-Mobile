# Family Hug — Android native (Kotlin + Jetpack Compose)

Worktree `feature/android-compose` (repo `FamilyHub-Mobile-android`). Port của app iOS native
(`native-apps/ios` — SwiftUI) sang Android, giữ nguyên domain, copy tiếng Việt và các rule của dự án.

**Quy tắc nguồn**: `docs/rules.md` (R1: action đổi trạng thái tại chỗ, không đổi màn hình; R2: trạng thái
thật, không fake success; R3: một layout, ba style; R4: guard tests). UI theo
`docs/design/Family_Hug_Adaptive_UI_Engineering_Spec.md` + `docs/adr/0007-adaptive-navigation-policy.md`.

## Build & test

```bash
cd native-apps/android
./gradlew :app:assembleDebug          # APK debug
./gradlew :app:testDebugUnitTest      # guard tests (R1/R2/R4)
./gradlew :app:installDebug           # lên thiết bị đang nối adb
```

Yêu cầu JDK 17 (đã pin `org.gradle.java.home` vào Android Studio JBR trong `gradle.properties` — dòng
machine-local, có thể chuyển sang `~/.gradle/gradle.properties`). Java 27 hệ thống không chạy được AGP 8.11.

Deep link F01 (mở từ ngoài): `adb shell am start -a android.intent.action.VIEW -d "familyhug://checkin/oc-demo"`

## Bảng ánh xạ iOS → Android (trạng thái port)

| iOS (`native-apps/ios/FamilyHug`) | Android (`app/src/main/kotlin/vn/familyhug/nativeapp`) | Trạng thái |
|---|---|---|
| `App/FamilyHugApp.swift` | `MainActivity.kt` + `features/shell/FamilyHugApp.kt` | ✅ ported |
| `Core/RouteView.swift` + `Core/Routes.swift` | NavHost routes + deep link `familyhug://checkin/{id}` | ✅ khung (các màn chưa port → `PendingPortScreen`, không fake nội dung) |
| `Features/Shell/RootView.swift` (tab bar) | Shell adaptive: `NavigationBar` compact / `NavigationRail` expanded (label từ 1100dp, ADR 0007) | ✅ ported |
| `Theme/Tokens.swift` + `docs/design-tokens.json` | `ui/Theme.kt` (Palette 3 mode × light/dark, SizeTokens, typography) | ✅ ported theo tokens.json |
| `Features/CheckIn/CheckInViewModel.swift` | `features/checkin/CheckInViewModel.kt` | ✅ ported |
| `Features/CheckIn/HeroCheckInButton.swift` | `features/checkin/HeroCheckInButton.kt` | ✅ ported (8 trạng thái hero, semantics label/value/hint) |
| `Features/CheckIn/CheckInContent.swift` | `features/checkin/CheckInContent.kt` | ✅ ported (F01: 1 CTA, không tab/SOS) |
| `Features/Home/HomeView.swift` | `features/home/HomeScreen.kt` | ✅ ported (greeting · question · hero · Call/Help ghim đáy, in-place) |
| `Features/Home/HeaderActions.swift` | `HomeScreen.kt` `HeaderActions` | ✅ ported (style + inbox, chỉ browse) |
| `HelpModel` trong `HomeView.swift` | `features/checkin/HelpViewModel.kt` | ✅ ported (1 chạm, không queue, sent-stays-sent) |
| `Core/Localization.swift` (tr()) | `core/Loc.kt` (vi = ngôn ngữ nguồn, key trùng `.xcstrings`) | ✅ các key đã dùng; EN chưa có |
| `Core/API/*` (APIClient, CheckInAPI…) | `core/Domain.kt` `InMemoryCheckInRepository` (demo parity iOS `-fhDemo`) | ⏳ chờ HTTP khi contract duyệt |
| `Features/Debug`, Widgets, Watch, Live Activity | — | ⏳ chưa port (cần Glance/wear module riêng) |
| `Features/Auth`, Onboarding, Family, Members, Schedules, Activity, Settings | routes đã khai báo | ⏳ `PendingPortScreen` trung thực, chưa fake |
| `Core/Roster/Session/Subscription` | — | ⏳ chưa port |
| `MediaQuery.displayFeatures` | `core/Fold.kt` `rememberFoldInfo()` (androidx.window) | ✅ phát hiện fold phân tách → fallback 1 pane |
| `WidgetPublisher`/poll status Help | — | ⏳ chưa port |

## Adaptive compliance (AGENTS.md)

- **Constraint-based layout**: `BoxWithConstraints` cho Home (nút hero nhường trước khi tràn, page scroll khi
  thiếu chỗ — spec §5); F01/E01 giới hạn 560dp.
- **Navigation ngang/dọc**: bottom bar ↔ rail theo window size class; ADR 0007 (không thanh riêng cho Duo/fold).
- **Foldable**: `rememberFoldInfo()` — fold phân tách → single pane an toàn; `resizeableActivity` +
  `configChanges` giữ state qua thay đổi cửa sổ (NavController/ViewModel nằm trên layout).
- **Safe areas/keyboard**: edge-to-edge + `enableEdgeToEdge`, insets qua Scaffold/safeDrawingPadding,
  `adjustResize`.
- **3 theme Standard/Senior/Kids**: `UiStyle` + `UiStyleController` (demo stand-in cho SettingsStore); chọn tại
  HeaderActions → Kiểu giao diện. Style chỉ đổi token, không đổi quyền (R3).
- **Dynamic text**: mọi cỡ chữ là sp theo tokens, không clamp, không FittedBox label quan trọng.
- **Accessibility**: TalkBack — hero `contentDescription`/`stateDescription`/`onClickLabel` = label/value/hint
  iOS; live region cho status line; announce tại chỗ khi send xong; nhấn-scale tắt khi tắt animation.

## Test evidence

- `./gradlew :app:testDebugUnitTest` — **19 tests, 0 failures**: guard tests cho check-in (single-flight,
  offline→queued không success, retry cùng id, expired khóa, already-confirmed), Help (không queue,
  sent-stays-sent, không client→failed), và a11y (label/value/hint/announcement theo trạng thái) — tương ứng
  `quick_checkin_test`/`one_tap_test` của Flutter (R4).
- `./gradlew :app:assembleDebug` — APK debug build thành công (AGP 8.11.1, Kotlin 2.2.20, BOM 2025.09.00).
- **Chạy thật trên thiết bị** (Samsung, 1080×2220, Android): đã cài và xác minh bằng screenshot qua adb:
  - E01 Home render đủ: greeting · câu hỏi · hero · Call/Help ghim đáy · 5 tab.
  - Chạm hero → **"Đã báo" xanh ngay tại chỗ, cùng màn hình, status "Gia đình đã nhận."** (R1/R2).
  - Deep link `familyhug://checkin/oc-early` → F01 **không có tab bar**, state NotDue "Mở lúc 13:00".
  - Đổi Kiểu giao diện Standard→Senior: token theo tokens.json (display 32→40sp, nút header 48→64dp);
    hero auto-size từng bước nên chữ không bị cắt khi nút bị cap 200dp (spec §5: không FittedBox cả canvas).

## Limitations đã biết (đừng claim quá)

- Chưa chạy matrix thiết bị (Duo/fold thật, tablet, large-text thật trên máy thật) — theo ADR 0007, hinge chỉ
  có synthetic test; **không tuyên bố hỗ trợ hardware chưa chạy**.
- Ở Senior trên màn hình thấp, dòng "Người nhận tin" nằm dưới vùng cuộn (nội dung cuộn được như iOS) — chưa
  golden-test pixel, chỉ xác minh bằng screenshot.
- Help status polling + Live Activity + widget: chưa port.
- HTTP API chưa nối (contract chưa duyệt) — toàn bộ data là demo in-memory.
- EN translation chưa có (vi là nguồn, như iOS hiện tại).
- `UiStyleController` là singleton demo; sẽ chuyển vào SettingsStore khi port Settings.
- Token `checkInDiameter` (264/288/264) lấy từ `docs/design-tokens.json` (nguồn chuẩn được sinh); iOS
  `Tokens.swift` đang dùng 220/260/240 — lệch số cũ, iOS nên cập nhật theo tokens.json.
