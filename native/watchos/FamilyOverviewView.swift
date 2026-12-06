import SwiftUI

/// Caregiver roles only (seesFamily). Counts are check-ins, not people. One glanceable view, no scrolling.
struct FamilyOverviewView: View {
    let family: FamilySummary
    let state: WatchState
    let masked: Bool

    var body: some View {
        let str = Strings(lang: state.lang)
        let done = family.confirmed ?? 0
        let wait = family.pending ?? 0
        let over = family.overdue ?? 0
        let total = max(family.totalCount, 1)
        VStack(spacing: 4) {
            StaleBadge(state: state)
            VStack(spacing: 0) {
                Text("\(done)/\(family.totalCount)").font(.system(size: 40, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text(str.done).font(.caption2).foregroundStyle(Theme.muted)
            }
            GeometryReader { g in
                HStack(spacing: 2) {
                    seg(Theme.successLight, done, total, g.size.width)
                    seg(Theme.warning, wait, total, g.size.width)
                    seg(Theme.emergencyLight, over, total, g.size.width)
                }
            }
            .frame(height: 8).clipShape(Capsule())
            .accessibilityElement().accessibilityLabel(str.barLabel(done, wait, over, family.totalCount))
            if over > 0 {
                Label(str.overdueCount(over), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.emergencyLight)
            } else {
                Label(str.nobodyOverdue, systemImage: "checkmark.circle.fill").foregroundStyle(Theme.successLight)
            }
            if !masked, let w = family.worst, let n = w.name {
                Text(str.worst(n, minutes: w.overdueMinutes ?? 0)).font(.footnote).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .font(.footnote.weight(.semibold)).minimumScaleFactor(0.7)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private func seg(_ c: Color, _ n: Int, _ total: Int, _ w: CGFloat) -> some View {
        if n > 0 { c.frame(width: max(w * CGFloat(n) / CGFloat(total) - 2, 2)) }
    }
}
