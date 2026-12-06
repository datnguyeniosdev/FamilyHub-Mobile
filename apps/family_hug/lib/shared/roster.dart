/// Who belongs to which family. One source of truth for member identity: Family overview (D),
/// Members (G), Schedules (H) and History (K) all read it. Replaced by the backend later.
class RosterEntry {
  const RosterEntry({
    required this.id,
    required this.familyId,
    required this.name,
    required this.phone,
  });
  final String id;
  final String familyId;
  final String name;
  final String phone;
}

class Roster {
  Roster() : entries = [..._seed];

  final List<RosterEntry> entries;

  static const _seed = [
    RosterEntry(
      id: 'ba',
      familyId: 'nguyen',
      name: 'Bà Lan',
      phone: '0901234567',
    ),
    RosterEntry(
      id: 'kid',
      familyId: 'nguyen',
      name: 'Bé Bin',
      phone: '0901234568',
    ),
    RosterEntry(
      id: 'me',
      familyId: 'nguyen',
      name: 'Mẹ Hà',
      phone: '0901234569',
    ),
    RosterEntry(
      id: 'teen',
      familyId: 'nguyen',
      name: 'Khoa',
      phone: '0901234570',
    ),
    RosterEntry(
      id: 'ong',
      familyId: 'nguyen',
      name: 'Ông Hải',
      phone: '0901234571',
    ),
    RosterEntry(
      id: 'cu',
      familyId: 'ngoai',
      name: 'Cụ Mai',
      phone: '0901234572',
    ),
  ];

  List<RosterEntry> of(String familyId) =>
      entries.where((e) => e.familyId == familyId).toList();
  RosterEntry? byId(String id) => entries.where((e) => e.id == id).firstOrNull;
  void add(RosterEntry e) => entries.add(e);
  void remove(String id) => entries.removeWhere((e) => e.id == id);
}
