import 'package:design_system/design_system.dart';

/// Permission. Decides what a user may do and which Home they land on (spec F02).
/// admin = Owner / family organizer. caregiver: looks after people. guardian: caregiver + manages
/// children's profiles. viewer: read-only. member: only their own check-ins.
/// The server must repeat every one of these checks; hiding UI is not security.
enum UserRole { admin, caregiver, guardian, viewer, member }

extension UserRolePermissions on UserRole {
  /// Sees the family dashboard, everyone's history and overdue alerts.
  bool get seesFamily => this != UserRole.member;
  bool get canManageSchedules =>
      this == UserRole.admin ||
      this == UserRole.caregiver ||
      this == UserRole.guardian;
  bool get canRemind => canManageSchedules;
  bool get canAddMembers => this == UserRole.admin || this == UserRole.guardian;
  bool get canChangeRoles => this == UserRole.admin;
  bool get canRemoveMembers => this == UserRole.admin;

  String get title => switch (this) {
    UserRole.admin => 'Chủ nhóm',
    UserRole.caregiver => 'Người chăm sóc',
    UserRole.guardian => 'Người giám hộ',
    UserRole.viewer => 'Người xem',
    UserRole.member => 'Thành viên',
  };

  String get hint => switch (this) {
    UserRole.admin => 'Toàn quyền: mời, phân quyền, lịch, chuyển quyền',
    UserRole.caregiver => 'Xem mọi người, gọi, nhắc và tạo lịch',
    UserRole.guardian => 'Như người chăm sóc, thêm và quản lý hồ sơ trẻ em',
    UserRole.viewer => 'Chỉ xem tình trạng được chia sẻ, không sửa gì',
    UserRole.member => 'Xác nhận của mình, gọi người thân, gửi Cần giúp',
  };
}

/// One app, many users: [role] sets permissions, [mode] only changes the look (theme tokens).
class Session {
  const Session({
    required this.role,
    required this.mode,
    this.signedIn = true,
    this.hasFamily = true,
    this.userId = 'me',
    this.displayName = 'Mẹ Hà',
  });
  final UserRole role;
  final AppThemeMode mode;
  final bool signedIn;
  final bool hasFamily;
  final String userId;
  final String displayName;

  Session copyWith({
    UserRole? role,
    AppThemeMode? mode,
    bool? signedIn,
    bool? hasFamily,
    String? userId,
    String? displayName,
  }) => Session(
    role: role ?? this.role,
    mode: mode ?? this.mode,
    signedIn: signedIn ?? this.signedIn,
    hasFamily: hasFamily ?? this.hasFamily,
    userId: userId ?? this.userId,
    displayName: displayName ?? this.displayName,
  );
}
