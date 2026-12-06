import SwiftUI

/// Wide windows (iPad, open Duo or fold, Mac): the intro lives permanently on the LEFT while sign-in happens on the RIGHT.
/// Three scenes change by themselves every 5 s (not with Reduce Motion) and can be swiped. Nothing here is an action.
struct OnboardingShowcase: View {
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    private let steps = OnboardingStep.all
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(steps) { step in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Image(step.image).resizable().scaledToFit()
                                .aspectRatio(6.0 / 5.0, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .background(Brand.panel)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .accessibilityHidden(true)
                            Text(L(step.title)).font(.title.weight(.bold)).foregroundStyle(Brand.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(L(step.text)).font(.body).foregroundStyle(Brand.inkSecondary)
                        }
                        .padding(.horizontal, 32).padding(.top, 40).padding(.bottom, 8)
                        .frame(maxWidth: 560).frame(maxWidth: .infinity)
                    }
                    .tag(step.id - 1)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 6) {
                ForEach(0..<steps.count, id: \.self) { i in
                    Capsule().fill(i == page ? Brand.primary : Brand.dotOff).frame(width: i == page ? 20 : 7, height: 7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("a11y_step_value", page + 1, steps.count))
            .padding(.vertical, 24)
        }
        .background(Brand.page)
        .onReceive(timer) { _ in
            guard !reduceMotion, !voiceOver else { return }   // a scene that changes under the reader's finger is hostile
            withAnimation(.easeInOut(duration: 0.4)) { page = (page + 1) % steps.count }
        }
    }
}

/// Width where the intro and sign-in sit side by side. By the width the window really has, not by device model.
let wideAuthMinWidth: CGFloat = 700

/// Phone: the content alone (intro steps come first, as before). Wide: intro left, content right.
struct AuthLayout<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        GeometryReader { geo in
            if geo.size.width >= wideAuthMinWidth {
                HStack(spacing: 0) {
                    OnboardingShowcase().frame(width: geo.size.width / 2)
                    Divider()
                    content.frame(maxWidth: .infinity)
                }
            } else {
                content
            }
        }
    }
}
