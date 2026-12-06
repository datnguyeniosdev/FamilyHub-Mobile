import 'package:flutter/material.dart' hide Text;
import '../l10n/translate.dart';
import 'app_text.dart';

import '../icons/app_icon.dart';
import '../tokens/app_colors.dart';
import 'app_avatar.dart';

class FamilyCallButton extends StatelessWidget {
  const FamilyCallButton({
    required this.name,
    required this.onPressed,
    super.key,
  });
  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: translate('Gọi $name'),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64, minHeight: 88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AppAvatar(name: name, size: 58),
                Positioned(
                  right: -8,
                  bottom: -4,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Center(
                      child: AppIconView(
                        AppIcon.phone,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  );
}
