import SwiftUI

/// A01 Splash. Picks up exactly where the system launch screen stops (same mark, same colour, same centre), then the name and
/// tagline fade in under it. Reduce Motion: everything is simply there.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        ZStack {
            Brand.page.ignoresSafeArea()
            VStack(spacing: 0) {
                Image("Logo").resizable().scaledToFit().frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
                    .shadow(color: Brand.primaryDeep.opacity(0.25), radius: 18, y: 8)
                    .accessibilityHidden(true)
                VStack(spacing: 6) {
                    Text("Family Hug").font(.largeTitle.weight(.bold)).foregroundStyle(Brand.primary)
                    Text("one_tap_peace_mind").font(.body).foregroundStyle(Brand.inkSecondary)
                }
                .padding(.top, 24)
                .opacity(shown || reduceMotion ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 8)
            }
        }
        .accessibilityElement(children: .combine)   // name and tagline, in the app language
        .onAppear { withAnimation(.easeOut(duration: 0.5).delay(0.15)) { shown = true } }
    }
}

/// A02 to A04. Illustration, title, text, progress, button. Scrolls when the screen is short or the text is large.
struct OnboardingStepView: View {
    let step: OnboardingStep
    let onNext: () -> Void
    let onSkip: () -> Void
    @Environment(\.dynamicTypeSize) private var type

    /// At accessibility text sizes the progress and button join the scrolling content: a fixed footer would leave the text almost no room.
    private var footerScrolls: Bool { type.isAccessibilitySize }

    private var footer: some View {
        VStack(spacing: 16) {
            HStack(spacing: 6) {
                ForEach(1...OnboardingStep.all.count, id: \.self) { i in
                    Capsule().fill(i == step.id ? Brand.primary : Brand.dotOff)
                        .frame(width: i == step.id ? 20 : 7, height: 7)
                }
            }
            // Read as one progress element (step N of 3), not as seven-point-tall shapes.
            .accessibilityRepresentation {
                ProgressView(value: Double(step.id), total: Double(OnboardingStep.all.count))
                    .accessibilityLabel(tr("a11y_step_value", step.id, OnboardingStep.all.count))
            }
            Button(L(step.button), action: onNext).buttonStyle(PrimaryButtonStyle())
                .accessibilityHint(step.id < OnboardingStep.all.count ? tr("a11y_double_tap_to_go") : tr("a11y_double_tap_to_start_using"))
        }
        .frame(maxWidth: 560)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(action: onSkip) {
                    // The frame is inside the label so the whole 48 pt box is the hit area, not just the text.
                    Text("skip").font(.body.weight(.bold)).foregroundStyle(Brand.primary)
                        .frame(minWidth: 48, minHeight: 48).contentShape(Rectangle())
                }
                .accessibilityHint(tr("a11y_double_tap_to_skip"))
            }
            .padding(.horizontal, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(step.image).resizable().scaledToFit()          // 768x640 = 6:5, never cropped
                        .aspectRatio(6.0 / 5.0, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .background(Brand.panel)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .accessibilityHidden(true)
                    Text(L(step.title)).font(.title.weight(.bold)).foregroundStyle(Brand.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(L(step.text)).font(.body).foregroundStyle(Brand.inkSecondary)
                    if footerScrolls { footer.padding(.top, 8) }
                }
                .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            if !footerScrolls {
                footer.padding(.horizontal, 24).padding(.bottom, 16).padding(.top, 8)
            }
        }
        .background(Brand.page)
    }
}

/// B01 Welcome.
struct WelcomeView: View {
    let onRegister: () -> Void
    let onLogin: () -> Void
    let onCode: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 24)
                Image("Logo").resizable().scaledToFit().frame(width: 110, height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).accessibilityHidden(true)
                Text("welcome_to_family_hug").font(.largeTitle.weight(.bold)).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("stay_in_touch_with").font(.body)
                    .foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.center)
                Spacer(minLength: 24)
                Button("create_account", action: onRegister).buttonStyle(PrimaryButtonStyle())
                Button("i_already_have_account", action: onLogin).buttonStyle(SecondaryButtonStyle())
                Button("sign_in_with_code", action: onCode).buttonStyle(SecondaryButtonStyle())
            }
            .padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .background(Brand.page)
    }
}
