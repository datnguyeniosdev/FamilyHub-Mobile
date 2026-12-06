import XCTest
@testable import FamilyHug

/// `docs/i18n/strings.json` is the one source of strings: every key complete, same placeholders, English snake_case,
/// and `tr(key)` reads the same text from the app bundle (the generated catalog).
final class StringCatalogTests: XCTestCase {
    /// The languages every key must have. Add "ja", "ko" here when their translations land.
    static let languages = ["vi", "en", "ja", "ko"]

    private static let strings: [String: [String: String]] = {
        // .../native-apps/ios/FamilyHugTests/StringCatalogTests.swift -> repo root
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { url.deleteLastPathComponent() }
        let data = try! Data(contentsOf: url.appendingPathComponent("docs/i18n/strings.json"))
        return try! JSONDecoder().decode([String: [String: String]].self, from: data)
    }()

    private let saved = UserDefaults.standard.string(forKey: "fh.lang")
    override func tearDown() { UserDefaults.standard.set(saved, forKey: "fh.lang") }

    /// Placeholder types by position: `%@ %lld` -> ["@", "lld"]; `%2$@ %1$lld` -> ["lld", "@"].
    private func placeholders(_ s: String) -> [String] {
        let re = try! NSRegularExpression(pattern: "%(?:(\\d+)\\$)?(@|lld)")
        var out: [Int: String] = [:]; var n = 0
        for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
            n += 1
            let pos = m.range(at: 1).location == NSNotFound ? n : Int((s as NSString).substring(with: m.range(at: 1)))!
            out[pos] = (s as NSString).substring(with: m.range(at: 2))
        }
        return out.sorted { $0.key < $1.key }.map(\.value)
    }

    func testEveryKeyIsEnglishSnakeCaseAndComplete() {
        let keyRE = try! NSRegularExpression(pattern: "^[a-z0-9]+(_[a-z0-9]+)*$")
        XCTAssertGreaterThan(Self.strings.count, 500)
        for (key, v) in Self.strings {
            XCTAssertNotNil(keyRE.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)), "bad key \(key)")
            for l in Self.languages { XCTAssertFalse((v[l] ?? "").trimmingCharacters(in: .whitespaces).isEmpty, "\(key): empty \(l)") }
            let ref = placeholders(v[Self.languages[0]] ?? "")
            for l in Self.languages.dropFirst() { XCTAssertEqual(placeholders(v[l] ?? ""), ref, "\(key): placeholders differ in \(l)") }
        }
    }

    func testTrReadsEachLanguageFromItsBundle() {
        let plain = Self.strings.filter { !($0.value["vi"] ?? "").contains("%") && !($0.value["en"] ?? "").contains("%") }.keys.sorted()
        let sample = (0..<10).map { plain[$0 * plain.count / 10] }
        for l in Self.languages {
            UserDefaults.standard.set(l, forKey: "fh.lang")
            for k in sample { XCTAssertEqual(tr(k), Self.strings[k]![l], "\(k) in \(l)") }
        }
        // Known keys with values.
        UserDefaults.standard.set("vi", forKey: "fh.lang")
        XCTAssertEqual(tr("settings_title"), Self.strings["settings_title"]!["vi"])
    }

    func testMissingLanguageFallsBackToEnglishAndUnknownKeyToItself() {
        UserDefaults.standard.set("ja", forKey: "fh.lang")   // no Japanese yet: English (until ja.lproj exists, then its own text)
        let k = "settings_title"
        XCTAssertEqual(tr(k), trValue(k, "ja") ?? Self.strings[k]!["en"])
        XCTAssertEqual(LanguageStore.resolve(.ja), "ja")
        XCTAssertEqual(tr("definitely_not_a_key"), "definitely_not_a_key")
        XCTAssertEqual(L("Một câu bất kỳ"), "Một câu bất kỳ")
    }
}
