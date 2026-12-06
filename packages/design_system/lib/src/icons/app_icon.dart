import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Every icon is a single-path 24x24 stroke SVG (about 250 bytes each).
/// Colour comes from the theme through a ColorFilter, so one asset serves every theme.
enum AppIcon {
  alert('alert'),
  baby('baby'),
  bell('bell'),
  book('book'),
  calendar('calendar'),
  check('check'),
  chevronDown('chevron_down'),
  chevronLeft('chevron_left'),
  chevronRight('chevron_right'),
  clock('clock'),
  copy('copy'),
  edit('edit'),
  eye('eye'),
  filter('filter'),
  globe('globe'),
  heart('heart'),
  home('home'),
  info('info'),
  lock('lock'),
  logout('logout'),
  mail('mail'),
  more('more'),
  motion('motion'),
  pause('pause'),
  phone('phone'),
  pill('pill'),
  pin('pin'),
  plus('plus'),
  qr('qr'),
  repeat('repeat'),
  send('send'),
  share('share'),
  shield('shield'),
  sliders('sliders'),
  smile('smile'),
  sos('sos'),
  swap('swap'),
  trash('trash'),
  type('type'),
  user('user'),
  users('users'),
  vol('vol'),
  wifiOff('wifi_off'),
  x('x'),
  briefcase('briefcase'),
  calendarClock('calendar_clock'),
  calendarX('calendar_x'),
  checkCheck('check_check'),
  circleAlert('circle_alert'),
  circleCheck('circle_check'),
  circlePause('circle_pause'),
  circleX('circle_x'),
  glassWater('glass_water'),
  handHeart('hand_heart'),
  handHelping('hand_helping'),
  keyRound('key_round'),
  mapPin('map_pin'),
  moon('moon'),
  scan('scan_line'),
  school('school'),
  skipForward('skip_forward'),
  smartphone('smartphone'),
  sparkles('sparkles'),
  sun('sun'),
  timerOff('timer_off'),
  userRoundCog('user_round_cog'),
  userRoundPlus('user_round_plus'),
  utensils('utensils');

  const AppIcon(this.file);
  final String file;
  String get asset => 'assets/icons/$file.svg';
}

class AppIconView extends StatelessWidget {
  const AppIconView(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
  });
  final AppIcon icon;
  final double size;
  final Color? color;

  /// Decorative icons next to a text label should leave this null (hidden from screen readers).
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFF000000);
    return SvgPicture.asset(
      icon.asset,
      package: 'design_system',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

/// Icon sizes (pt/dp) by role. The touch target is separate: 48 standard, 64 senior (never shrink it for a small glyph).
abstract final class AppIconSize {
  static const inline = 16.0;
  static const supporting = 20.0;
  static const standard = 24.0; // navigation, toolbar, rows
  static const prominent = 32.0; // routine pickers and detail
  static const hero = 48.0; // hero check-in glyph
  static const heroSenior = 56.0;
  static const emptyState = 64.0;
}
