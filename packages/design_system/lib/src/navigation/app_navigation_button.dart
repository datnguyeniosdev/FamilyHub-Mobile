import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons/app_icon.dart';
import '../l10n/translate.dart';
import '../tokens/app_colors.dart';
import 'app_navigation_tokens.dart';

/// What a navigation control means. Screens pick a role; icon, style and label follow from it.
enum NavigationButtonRole {
  back,
  close,
  cancel,
  add,
  edit,
  done,
  save,
  more,
  search,
  filter,
  settings,
  notifications,
  share,
  refresh,
  help,
  delete,
  switchFamily,
  makePrimary,
  scanCode,
}

enum NavigationButtonStyle { plain, tinted, prominent, grouped, destructive }

extension NavigationButtonRoleInfo on NavigationButtonRole {
  /// Spec section 7 mapping.
  NavigationButtonStyle get defaultStyle => switch (this) {
    NavigationButtonRole.cancel ||
    NavigationButtonRole.edit ||
    NavigationButtonRole.refresh => NavigationButtonStyle.plain,
    NavigationButtonRole.done ||
    NavigationButtonRole.save => NavigationButtonStyle.prominent,
    NavigationButtonRole.delete => NavigationButtonStyle.destructive,
    _ => NavigationButtonStyle.tinted,
  };

  /// Roles drawn as words, because an icon alone would be ambiguous.
  bool get isText => switch (this) {
    NavigationButtonRole.cancel ||
    NavigationButtonRole.done ||
    NavigationButtonRole.save => true,
    _ => false,
  };

  /// Vietnamese is the source language; [translate] supplies English.
  String get defaultLabel => translate(switch (this) {
    NavigationButtonRole.back => 'Quay lại',
    NavigationButtonRole.close => 'Đóng',
    NavigationButtonRole.cancel => 'Hủy',
    NavigationButtonRole.add => 'Thêm',
    NavigationButtonRole.edit => 'Sửa',
    NavigationButtonRole.done => 'Xong',
    NavigationButtonRole.save => 'Lưu',
    NavigationButtonRole.more => 'Thêm tùy chọn',
    NavigationButtonRole.search => 'Tìm kiếm',
    NavigationButtonRole.filter => 'Lọc',
    NavigationButtonRole.settings => 'Cài đặt',
    NavigationButtonRole.notifications => 'Thông báo',
    NavigationButtonRole.share => 'Chia sẻ',
    NavigationButtonRole.refresh => 'Làm mới',
    NavigationButtonRole.help => 'Trợ giúp',
    NavigationButtonRole.delete => 'Xóa',
    NavigationButtonRole.switchFamily => 'Chuyển gia đình',
    NavigationButtonRole.makePrimary => 'Đặt làm số chính',
    NavigationButtonRole.scanCode => 'Quét mã QR',
  });

  Widget icon(Color color, double size) {
    Widget app(AppIcon i) => AppIconView(i, size: size, color: color);
    Widget cup(IconData d) => Icon(d, size: size, color: color);
    return switch (this) {
      NavigationButtonRole.back => app(AppIcon.chevronLeft),
      NavigationButtonRole.close => app(AppIcon.x),
      NavigationButtonRole.add => app(AppIcon.plus),
      NavigationButtonRole.edit => app(AppIcon.edit),
      NavigationButtonRole.more => app(AppIcon.more),
      NavigationButtonRole.filter => app(AppIcon.filter),
      NavigationButtonRole.notifications => app(AppIcon.bell),
      NavigationButtonRole.share => app(AppIcon.share),
      NavigationButtonRole.delete => app(AppIcon.trash),
      NavigationButtonRole.switchFamily => app(AppIcon.swap),
      NavigationButtonRole.makePrimary => app(AppIcon.pin),
      NavigationButtonRole.scanCode => app(AppIcon.scan),
      NavigationButtonRole.done ||
      NavigationButtonRole.save => app(AppIcon.check),
      NavigationButtonRole.search => cup(CupertinoIcons.search),
      NavigationButtonRole.settings => cup(CupertinoIcons.gear),
      NavigationButtonRole.refresh => cup(CupertinoIcons.refresh),
      NavigationButtonRole.help => cup(CupertinoIcons.question_circle),
      NavigationButtonRole.cancel => const SizedBox.shrink(),
    };
  }
}

/// The one navigation control. Feature screens choose a [role] and a callback; they never set colours or sizes.
class AppNavigationButton extends StatefulWidget {
  const AppNavigationButton({
    required this.role,
    required this.onPressed,
    this.style,
    this.label,
    this.text,
    this.enabled = true,
    this.loading = false,
    this.badge,
    this.tooltip,
    super.key,
  });

  final NavigationButtonRole role;

  /// Null disables the button, like any Flutter button.
  final VoidCallback? onPressed;

  /// Null uses the role's default (spec section 7).
  final NavigationButtonStyle? style;

  /// Accessibility label. Null uses the role's localized default.
  final String? label;

  /// Visible text next to or instead of the icon. Text roles show their label by default.
  final String? text;
  final bool enabled;
  final bool loading;

  /// Small count on the corner (unread notifications). Zero or null shows nothing.
  final int? badge;
  final String? tooltip;

  @override
  State<AppNavigationButton> createState() => _AppNavigationButtonState();
}

class _AppNavigationButtonState extends State<AppNavigationButton> {
  bool _pressed = false;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _active =>
      widget.enabled && !widget.loading && widget.onPressed != null;

  void _tap() {
    // Repeat taps within 400 ms count once, so a double tap never navigates twice.
    final now = DateTime.now();
    if (now.difference(_last) < const Duration(milliseconds: 400)) return;
    _last = now;
    HapticFeedback.selectionClick();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavTokens.of(context);
    final style = widget.style ?? widget.role.defaultStyle;
    final label = widget.label ?? widget.role.defaultLabel;
    final text = widget.text ?? (widget.role.isText ? label : null);
    final (bg, fg) = switch (style) {
      NavigationButtonStyle.prominent => (
        NavTokens.prominentBackground,
        NavTokens.prominentForeground,
      ),
      NavigationButtonStyle.tinted || NavigationButtonStyle.grouped => (
        NavTokens.tintedBackground,
        NavTokens.tintedForeground,
      ),
      NavigationButtonStyle.destructive => (
        AppColors.emergencyTint,
        AppColors.emergencyDeep,
      ),
      // Plain sits straight on the page, which may be dark: use the theme's own accent, not the fixed teal.
      NavigationButtonStyle.plain => (
        Colors.transparent,
        Theme.of(context).colorScheme.primary,
      ),
    };
    final color = _active ? fg : fg.withValues(alpha: 0.38);

    Widget face;
    if (widget.loading) {
      face = SizedBox.square(
        dimension: nav.iconSize,
        child: const CupertinoActivityIndicator(),
      );
    } else if (text != null) {
      face = Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: nav.actionTextSize,
          fontWeight: style == NavigationButtonStyle.prominent
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      );
    } else {
      face = widget.role.icon(color, nav.iconSize);
      // Direction-aware icons point the other way in right-to-left languages.
      if (widget.role == NavigationButtonRole.back &&
          Directionality.of(context) == TextDirection.rtl) {
        face = Transform.flip(flipX: true, child: face);
      }
    }

    final shaped = text != null
        // Words: capsule for filled styles, bare for plain.
        ? Container(
            height: nav.visualDiameter,
            padding: EdgeInsets.symmetric(
              horizontal: style == NavigationButtonStyle.plain ? 8 : 16,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(nav.visualDiameter / 2),
            ),
            // A Row, not `alignment`: alignment would stretch the capsule to all the width it is offered.
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [Flexible(child: face)],
            ),
          )
        : Container(
            width: nav.visualDiameter,
            height: nav.visualDiameter,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: face,
          );

    Widget button = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: nav.minTouchTarget,
        minHeight: nav.minTouchTarget,
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: AnimatedOpacity(
          // Immediate pressed feedback without a Material ripple.
          opacity: _pressed ? 0.55 : 1,
          duration: const Duration(milliseconds: 80),
          child: shaped,
        ),
      ),
    );

    final count = widget.badge ?? 0;
    if (count > 0) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          PositionedDirectional(
            top: 2,
            end: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.emergency,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    button = Semantics(
      button: true,
      enabled: _active,
      label: count > 0 ? '$label, $count' : label,
      excludeSemantics: true,
      onTap: _active ? _tap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _active ? (_) => setState(() => _pressed = true) : null,
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _active ? _tap : null,
        child: button,
      ),
    );
    final tip = widget.tooltip ?? (text == null ? label : null);
    return tip == null ? button : Tooltip(message: tip, child: button);
  }
}
