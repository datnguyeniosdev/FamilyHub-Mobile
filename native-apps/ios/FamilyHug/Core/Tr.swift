import Foundation
import Observation
import os

/// Languages the app ships. `strings.json` may carry any of these; add a code here, in `project.yml`
/// (CFBundleLocalizations) and in `LanguageStore.supported`, nothing else needs rewiring.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, vi, en, ja, ko
    var id: String { rawValue }
    /// Language names are shown in their own language (never translated).
    var title: String {
        switch self {
        case .system: tr("system_default")
        case .vi: "Tiếng Việt"   // i18n:native
        case .en: "English"
        case .ja: "日本語"
        case .ko: "한국어"
        }
    }
}

/// The language choice, saved. SwiftUI literals (`Text("key")`) follow `locale`; text built at run time goes through `tr(_:)`.
@MainActor @Observable
final class LanguageStore {
    private static let key = "fh.lang"
    var choice: AppLanguage { didSet { UserDefaults.standard.set(choice.rawValue, forKey: Self.key); Self.tellWidgets(choice) } }
    init() {
        var c = AppLanguage(rawValue: UserDefaults.standard.string(forKey: Self.key) ?? "") ?? .system
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-fhLang"), i + 1 < a.count, let l = AppLanguage(rawValue: a[i + 1]) { c = l }
        #endif
        choice = c
        // `tr(_:)` reads the saved value from any thread, so a launch override must be saved as well (didSet does not run in init).
        UserDefaults.standard.set(c.rawValue, forKey: Self.key)
        Self.tellWidgets(c)   // at launch too, so the widgets know the language before any change
    }
    /// Widgets and Live Activities follow the app language (copied into the App Group). Not on the watch (Tr.swift is shared with it).
    private static func tellWidgets(_ c: AppLanguage) {
        #if !os(watchOS)
        WidgetPublisher.publishLanguage(c.rawValue)
        #endif
    }
    /// Codes with a `<code>.lproj` in the app bundle.
    nonisolated static let supported = ["vi", "en", "ja", "ko"]
    /// "vi", "en", "ja" or "ko" (system: the device's first language when supported, Vietnamese otherwise).
    var code: String { Self.resolve(choice) }
    var locale: Locale { Locale(identifier: code) }

    nonisolated static func resolve(_ c: AppLanguage) -> String {
        guard c == .system else { return c.rawValue }
        let first = Locale.preferredLanguages.first ?? "vi"
        return supported.first { first.hasPrefix($0) } ?? "vi"
    }
    /// Read by `tr(_:)` from any thread.
    nonisolated static var currentCode: String {
        resolve(AppLanguage(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system)
    }
}

/// `<code>.lproj` bundles, loaded once (tr() runs on every thread).
private final class LprojCache: @unchecked Sendable {
    static let shared = LprojCache()
    private let lock = NSLock()
    private var bundles: [String: Bundle?] = [:]
    func bundle(_ code: String) -> Bundle? {
        lock.lock(); defer { lock.unlock() }
        if let b = bundles[code] { return b }
        let b = Bundle.main.path(forResource: code, ofType: "lproj").flatMap { Bundle(path: $0) }
        bundles[code] = b
        return b
    }
}

/// The value of `key` in one language, nil when that language lacks it.
nonisolated func trValue(_ key: String, _ code: String) -> String? {
    let none = "\u{0}missing"
    guard let b = LprojCache.shared.bundle(code) else { return nil }
    let v = b.localizedString(forKey: key, value: none, table: nil)
    return v == none ? nil : v
}

/// Run-time translation by KEY (`strings.json`): the chosen language, else English, else the key itself.
/// A key that no language has is logged in DEBUG as `MISSING_STRING key=...` so it cannot hide.
nonisolated func tr(_ key: String) -> String {
    let code = LanguageStore.currentCode
    if let v = trValue(key, code) ?? (code == "en" ? nil : trValue(key, "en")) { return v }
    #if DEBUG
    print("MISSING_STRING key=\(key)")
    Logger(subsystem: "vn.familyhug.native", category: "i18n").error("MISSING_STRING key=\(key, privacy: .public)")
    #endif
    return key
}

/// Same, with values: `tr("overdue_by_value", minutes)`. Numbers go in as `%lld`, text as `%@`.
nonisolated func tr(_ key: String, _ args: CVarArg...) -> String {
    String(format: tr(key), locale: Locale(identifier: LanguageStore.currentCode), arguments: args)
}

/// For text that may be a key OR already display text (components that take a `String`, server messages, demo content).
/// Never logs: unknown text is returned as it is.
nonisolated func L(_ text: String) -> String {
    let code = LanguageStore.currentCode
    return trValue(text, code) ?? (code == "en" ? nil : trValue(text, "en")) ?? text
}
