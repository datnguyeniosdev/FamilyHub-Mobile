import Foundation

/// Who belongs to which family: one source of truth for member identity. Family overview, Members, Schedules and
/// History all read it (mirrors `shared/roster.dart`). Replaced by the backend later.
struct RosterEntry: Identifiable, Hashable {
    let id: String
    let familyId: String
    var name: String
    var phone: String
}

struct Family: Identifiable, Hashable {
    let id: String
    let name: String
}

#if DEBUG
/// Demo fixtures: DEBUG builds only (`-fhDemo` and tests). Release has none.
enum Demo {
    static let families = [Family(id: "nguyen", name: "Gia đình Nguyễn"), Family(id: "ngoai", name: "Nhà ngoại")]   // i18n:demo
    static let roster: [RosterEntry] = [
        .init(id: "ba", familyId: "nguyen", name: "Bà Lan", phone: "0901234567"),   // i18n:demo
        .init(id: "kid", familyId: "nguyen", name: "Bé Bin", phone: "0901234568"),   // i18n:demo
        .init(id: "me", familyId: "nguyen", name: "Mẹ Hà", phone: "0901234569"),   // i18n:demo
        .init(id: "teen", familyId: "nguyen", name: "Khoa", phone: "0901234570"),
        .init(id: "ong", familyId: "nguyen", name: "Ông Hải", phone: "0901234571"),   // i18n:demo
        .init(id: "cu", familyId: "ngoai", name: "Cụ Mai", phone: "0901234572"),   // i18n:demo
    ]
    /// Demo logins (password `familyhug`): ha@ owner, cham@ caregiver, giamho@ guardian, xem@ viewer, ba@ member.
    static let password = "familyhug"
}
#endif
