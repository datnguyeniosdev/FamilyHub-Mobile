import 'package:flutter/material.dart' hide Text;
import '../l10n/translate.dart';
import 'app_text.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'app_avatar.dart';
import 'app_card.dart';
import 'icon_tile.dart';

/// Visible label above the field (never placeholder-only), error text under it with an icon.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.obscure = false,
    this.keyboard,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.maxLength,
    this.suffix,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final bool obscure;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;

  /// Action inside the field, at its end (for example scan a QR code). Keep it a 48 pt target.
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          textInputAction: textInputAction,
          maxLength: maxLength,
          style: TextStyle(
            fontSize: t.subFont,
            fontWeight: FontWeight.w700,
            color: t.text,
          ),
          decoration: InputDecoration(
            hintText: hint == null ? null : translate(hint!),
            counterText: '',
            suffixIcon: suffix,
            filled: true,
            fillColor: t.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: error == null ? t.border : AppColors.emergency,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: error == null ? t.accent : AppColors.emergency,
                width: 2,
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                AppIconView(AppIcon.alert, size: 16, color: t.danger),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: t.danger,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Title for a group of rows.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.headlineMedium),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Tappable row with optional avatar/icon, subtitle and trailing widget. Minimum 56px high.
class SettingRow extends StatelessWidget {
  const SettingRow({
    required this.title,
    this.subtitle,
    this.icon,
    this.avatarName,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.selected = false,
    super.key,
  });
  final String title;
  final String? subtitle;
  final AppIcon? icon;
  final String? avatarName;

  /// Tablet master-detail: marks the row whose detail is open on the right.
  final bool selected;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? context.tokens.danger : context.tokens.text;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: AppCard(
          tint: selected ? [context.tokens.sage, context.tokens.sage] : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                if (avatarName != null) ...[
                  AppAvatar(name: avatarName!, size: 44),
                  const SizedBox(width: 12),
                ] else if (icon != null) ...[
                  IconTile(
                    icon!,
                    style: IconTileStyle.recessed,
                    size: IconTileSize.small,
                    color: destructive ? color : context.tokens.accent,
                    background: destructive
                        ? Color.alphaBlend(
                            color.withValues(alpha: 0.10),
                            context.tokens.surface,
                          )
                        : context.tokens.sage,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: color,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
                trailing ??
                    (onTap == null
                        ? const SizedBox.shrink()
                        : const AppIconView(AppIcon.chevronRight, size: 22)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One tap switch row. [locked] shows the switch on and disabled, with [subtitle] explaining why.
class ToggleRow extends StatelessWidget {
  const ToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.locked = false,
    super.key,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool locked;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    label: translate(title),
    child: AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: locked ? null : onChanged,
            activeTrackColor: AppColors.success,
          ),
        ],
      ),
    ),
  );
}

/// Large selectable card (mode picker, role picker, kind picker). Shows a check chip when selected.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
    super.key,
  });
  final String title;
  final String? subtitle;
  final AppIcon? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? context.tokens.accent : Colors.transparent,
            width: 3,
          ),
        ),
        child: AppCard(
          tint: selected ? const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)] : null,
          child: Row(
            children: [
              if (icon != null) ...[
                AppIconView(icon!, size: 28),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
              if (selected)
                const AppIconView(
                  AppIcon.check,
                  size: 26,
                  color: AppColors.success,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Empty state with a clear next step.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    this.message,
    this.icon = AppIcon.smile,
    this.action,
    super.key,
  });
  final String title;
  final String? message;
  final AppIcon icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconView(icon, size: 44, color: context.tokens.accent),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 16), child: action),
        ],
      ),
    ),
  );
}
