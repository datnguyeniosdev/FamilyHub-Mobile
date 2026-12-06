import SwiftUI

/// Pieces shared by D01-D04. Status is text + icon, never colour alone. "Pending" is not "unsafe": we never infer safety.

func familyHM(_ d: Date?) -> String {
    guard let d else { return "" }
    return d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
}

/// Spoken text of the family screens. Pure builders (unit tested); the language is read at call time.
enum FamilyA11y {
    /// "2 of 5 done, 1 waiting, 2 overdue" as one sentence for the dashboard summary.
    static func summary(done: Int, waiting: Int, overdue: Int, total: Int) -> String {
        tr("value_done_value_waiting", done, total, waiting, overdue)
    }
    /// One element for an overdue person: name, question, level word, how long.
    static func overdueRow(_ m: DashMember) -> String {
        tr("value_level_value_overdue", m.name, L(m.question), m.level.text, overdueLabel(m.overdueMinutes))
    }
    /// Name, question and time (a placeholder time "--:--" is not spoken).
    static func memberLabel(_ m: DashMember) -> String {
        m.timeLabel.hasPrefix("-") ? tr("%@, %@", m.name, L(m.question)) : tr("value_at_value", m.name, L(m.question), m.timeLabel)
    }
    static func status(_ m: DashMember) -> String { familyStatusText(m) }
}

/// Honest server state in place: loading, offline or an error, with a retry. Shows nothing when all is well.
struct SrvStateBanner: View {
    let state: SrvState
    var note: String? = nil
    var retry: (() -> Void)? = nil
    var body: some View {
        if let m = state.message {
            Card(tint: state == .loading ? Brand.sage : Brand.surface) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(L(m), systemImage: state == .loading ? "arrow.triangle.2.circlepath" : "wifi.exclamationmark")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Brand.ink)
                        if let note { Text(L(note)).font(.footnote).foregroundStyle(Brand.inkSecondary) }
                    }
                    .accessibilityElement(children: .combine)
                    // The retry button stays its own element: VoiceOver must be able to reach it.
                    if state != .loading, let retry { Button("try_again", action: retry).frame(minHeight: 48) }
                }
            }
            .onAppear { if state != .loading { A11y.announce(m) } }
        }
    }
}

struct FamilyStatusPill: View {
    let text: String, symbol: String, tint: Color
    var body: some View {
        Label(L(text), systemImage: symbol).font(.footnote.weight(.semibold)).foregroundStyle(Brand.ink)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(tint.opacity(0.22), in: Capsule())
    }
    init(_ text: String, symbol: String, tint: Color) { self.text = text; self.symbol = symbol; self.tint = tint }
    init(_ m: DashMember) {
        switch m.status {
        case .confirmed: self.init(tr("confirmed"), symbol: "checkmark.circle", tint: Brand.success)
        case .pending: self.init(tr("waiting_to_confirm"), symbol: "clock", tint: Brand.warning)
        case .overdue: self.init(tr("overdue"), symbol: "exclamationmark.triangle.fill", tint: Brand.emergency)
        }
    }
}

extension OverdueLevel {
    var color: Color { switch self { case .heavy: Brand.emergency; case .medium: Brand.warning; case .light: Brand.dotOff } }
}

/// An overdue person: a bar on the left (colour by level), name, what was asked, how long, level as text + icon.
struct FamilyOverdueRow: View {
    let m: DashMember
    var selected = false
    let onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 0) {
                Rectangle().fill(m.level.color).frame(width: 5)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.headline).foregroundStyle(Brand.ink)
                    Text(L(m.question)).font(.subheadline).foregroundStyle(Brand.inkSecondary)
                    HStack(spacing: 10) {
                        Label { Text(m.level.text).foregroundStyle(Brand.ink) } icon: { Image(systemName: m.level.symbol).foregroundStyle(m.level.iconColor) }
                            .font(.footnote.weight(.semibold))
                        Text(overdueLabel(m.overdueMinutes)).font(.footnote.weight(.bold)).foregroundStyle(Brand.ink)
                    }.padding(.top, 2)
                }
                .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
                    .padding(.trailing, 14)
            }
            .frame(minHeight: 60)
            .background(selected ? Brand.sage : Brand.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FamilyA11y.overdueRow(m))
        .accessibilityHint(tr("a11y_opens_status_details"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// A person with today's status. Used in the dashboard list and the D03 list.
struct FamilyMemberRow: View {
    let m: DashMember
    let onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                AvatarView(name: m.name, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(m.name).font(.headline).foregroundStyle(Brand.ink)
                    Text(verbatim: "\(m.timeLabel) · \(L(m.question))").font(.subheadline).foregroundStyle(Brand.inkSecondary)
                    FamilyStatusPill(m).padding(.top, 3)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            }
            .padding(14).frame(minHeight: 60)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FamilyA11y.memberLabel(m))
        .accessibilityValue(familyStatusText(m))
        .accessibilityHint(tr("a11y_opens_status_details"))
        .accessibilityAddTraits(.isButton)
    }
}

func familyStatusText(_ m: DashMember) -> String {
    switch m.status { case .confirmed: tr("confirmed"); case .pending: tr("waiting_to_confirm"); case .overdue: tr("overdue") }
}

/// Proportional bar plus three plain labels (colour dot + text, no border, not buttons). The lists behind each count
/// are reached from the overdue section and the member list below. Hidden from VoiceOver: the dashboard summary
/// sentence ("2 of 5 done, 1 waiting, 2 overdue") says the same in one go.
struct FamilyStatusBar: View {
    let done: Int, waiting: Int, overdue: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let total = max(done + waiting + overdue, 1)
                HStack(spacing: 2) {
                    seg(Brand.success, done, total, g.size.width)
                    seg(Brand.warning, waiting, total, g.size.width)
                    seg(Brand.emergency, overdue, total, g.size.width)
                }
            }
            .frame(height: 12).clipShape(Capsule()).background(Brand.sage, in: Capsule())
            HStack(spacing: 16) {
                label(tr("done_value", done), Brand.success, "checkmark.circle.fill")
                label(tr("waiting_value", waiting), Brand.warning, "clock.fill")
                label(tr("overdue_value", overdue), Brand.emergency, "exclamationmark.triangle.fill")
            }
        }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func seg(_ c: Color, _ n: Int, _ total: Int, _ w: CGFloat) -> some View {
        if n > 0 { c.frame(width: max(0, (w - 4) * CGFloat(n) / CGFloat(total))) }
    }
    /// Icon plus text, so the state is not told by colour alone.
    private func label(_ text: String, _ tint: Color, _ symbol: String) -> some View {
        Label { Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.ink) }
            icon: { Image(systemName: symbol).foregroundStyle(tint) }
            .labelStyle(.titleAndIcon)
    }
}
