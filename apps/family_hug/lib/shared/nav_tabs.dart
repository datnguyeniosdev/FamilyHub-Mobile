import 'package:design_system/design_system.dart';

import '../features/session/domain/session.dart';

class NavTab {
  const NavTab(this.path, this.label, this.icon);
  final String path;
  final String label;
  final AppIcon icon;
}

/// Where the user can go from the top level. One list for the tab bar and the tablet rail, the same for every
/// family-side role (viewer included: it only differs in what it may change, not in how it looks).
/// Spec V3 navigation: caregiver side Home / Routines / Family / Settings; members Home / History / Settings.
List<NavTab> tabsFor(Session s) => [
  const NavTab('/', 'Trang chủ', AppIcon.home),
  if (s.role.seesFamily) ...const [
    NavTab('/schedules', 'Lịch', AppIcon.calendar),
    NavTab('/admin/members', 'Gia đình', AppIcon.users),
  ] else
    const NavTab('/history', 'Lịch sử', AppIcon.clock),
  const NavTab('/profile', 'Cài đặt', AppIcon.user),
];
