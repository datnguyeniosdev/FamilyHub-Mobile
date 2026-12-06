import SwiftUI

/// Member: type the 6 digits, see who you are signing in as, one tap. (QR scan is not ported yet.)
struct CodeLoginView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var code = ""
    @State private var who: PairCode?
    @State private var error: String?

    var body: some View {
        FormPage(title: tr("sign_in_with_code")) {
            Text("enter_6_digits_family").font(.body).foregroundStyle(Brand.inkSecondary)
            FormField(label: env.live ? tr("sign_in_code") : tr("6_digit_code"), text: $code, hint: env.live ? "ABCD2345" : "000000", error: error,
                      keyboard: env.live ? .asciiCapable : .numberPad, content: .oneTimeCode)
                .onChange(of: code) { _, v in changed(v) }
                .onChange(of: who) { _, p in if let p { A11y.announce(tr("a11y_this_code_is_for", p.name)) } }
            if let who {
                HStack(spacing: 14) {
                    AvatarView(name: who.name, size: 56)
                    Text(who.name).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                    Spacer()
                }
                .padding(16).background(Brand.sage, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityElement(children: .combine)
                Text("not_you_ask_manager").font(.footnote).foregroundStyle(Brand.inkSecondary)
            }
        } bottom: {
            ActionButton(title: who.map { tr("sign_in_as_value", $0.name) } ?? tr("sign_in"), loading: env.auth.busy, enabled: who != nil) {
                #if DEBUG
                if !env.live {
                    if let f = env.auth.signIn(code: code, session: env.session) { error = f.message; who = nil }
                    return
                }
                #endif
                Task { if let f = await env.auth.signInLive(code: code, session: env.session) { error = f.message; who = nil } }
            }
        }
    }

    private func changed(_ v: String) {
        env.auth.bind(env)
        #if DEBUG
        if !env.live { changedDemo(v); return }
        #endif
        changedLive(v)
    }

    #if DEBUG
    private func changedDemo(_ v: String) {
        let digits = String(v.filter(\.isNumber).prefix(6))
        if digits != v { code = digits; return }
        guard digits.count == 6 else { who = nil; error = nil; return }
        switch env.auth.peekCode(digits) {
        case .success(let p): who = p; error = nil
        case .failure(let f): who = nil; error = f.message
        }
    }
    #endif

    /// Server codes are 8 letters/digits. Preview as soon as all 8 are typed; stale answers are dropped.
    private func changedLive(_ v: String) {
        let c = String(v.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(8))
        if c != v { code = c; return }
        guard c.count == 8 else { who = nil; error = nil; return }
        Task {
            let r = await env.auth.peekCodeLive(c)
            guard code == c else { return }
            switch r {
            case .success(let p): who = p; error = nil
            case .failure(let f): who = nil; error = f.message
            }
        }
    }
}
