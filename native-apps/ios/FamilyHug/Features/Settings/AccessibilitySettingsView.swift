import SwiftUI

/// L03 Accessibility: appearance, text size, haptics, reduced motion. Text size and motion apply right away.
struct AccessibilitySettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var st = env.settings
        FHPage(title: tr("accessibility")) {
            SectionTitle(tr("appearance"))
            chips(Appearance.allCases.map { a in (a.title, st.appearance == a, { st.appearance = a }) })
            SectionTitle(tr("text_size"))
            chips(SettingsStore.textScales.enumerated().map { i, t in (t.label, st.textScaleIndex == i, { st.textScaleIndex = i }) })
            Card { Text("preview_text_are_you").font(.body.weight(.semibold)).foregroundStyle(Brand.ink) }
            ToggleRow(title: tr("vibrate_when_done"), subtitle: tr("light_vibration_after_confirming"), isOn: $st.haptics).padding(.top, 8)
            ToggleRow(title: tr("reduce_motion"), subtitle: tr("turn_off_transition_effects"), isOn: $st.reduceMotion)
            SettingNav(title: tr("interface_style"), subtitle: styleTitle(env.session.style), symbol: "slider.horizontal.3") { router.push(.modeSettings) }
        }
    }

    private func chips(_ items: [(String, Bool, () -> Void)]) -> some View {
        FlowLayout(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                Button(action: it.2) {
                    Text(L(it.0)).font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 48)
                        .foregroundStyle(it.1 ? Brand.onPrimary : Brand.ink)
                        .background(it.1 ? Brand.primary : Brand.sage, in: Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(it.1 ? .isSelected : [])
                .accessibilityLabel(L(it.0))
            }
        }
    }
}

/// Wraps children onto new lines (large text never overflows).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { arrange(proposal.width ?? 320, subviews).size }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in arrange(b.width, subviews).points.enumerated() { subviews[i].place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0, pts: [CGPoint] = []
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width { x = 0; y += row + spacing; row = 0 }
            pts.append(CGPoint(x: x, y: y)); x += s.width + spacing; row = max(row, s.height); maxX = max(maxX, x - spacing)
        }
        return (pts, CGSize(width: maxX, height: y + row))
    }
}
