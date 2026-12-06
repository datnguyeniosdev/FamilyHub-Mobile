import 'package:flutter/material.dart' hide Text;
import 'app_text.dart';

/// Initials avatar. Swap for the 3D clay portraits when art assets ship (see asset manifest).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    required this.name,
    this.size = 48,
    this.tint = const Color(0xFFDCEBDD),
    super.key,
  });
  final String name;
  final double size;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).last.characters.first.toUpperCase();
    return Semantics(
      label: name,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: tint),
        child: Text(
          initial,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF00423D),
          ),
        ),
      ),
    );
  }
}
