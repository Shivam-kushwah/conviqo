import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'authed_image.dart';

class AppAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final bool showOnlineDot;

  final IconData? icon;

  final int? imageId;

  const AppAvatar({
    super.key,
    required this.name,
    this.radius = 24,
    this.imageId,
    this.showOnlineDot = false,
    this.icon,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Color get _bg {
    final palette = [
      const Color(0xFF2563EB),
      const Color(0xFF7C3AED),
      const Color(0xFF0EA5E9),
      const Color(0xFF10B981),
      const Color(0xFFF59E0B),
      const Color(0xFFEF4444),
    ];
    return palette[name.hashCode.abs() % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final Widget avatar = imageId != null
        ? ClipOval(
            child: AuthedImage(
              attachmentId: imageId!,
              width: radius * 2,
              height: radius * 2,
            ),
          )
        : CircleAvatar(
            radius: radius,
            backgroundColor: _bg.withValues(alpha: 0.15),
            child: icon != null
                ? Icon(icon, color: _bg, size: radius)
                : Text(
                    _initials,
                    style: TextStyle(
                      color: _bg,
                      fontWeight: FontWeight.w700,
                      fontSize: radius * 0.7,
                    ),
                  ),
          );

    if (!showOnlineDot) return avatar;

    return Stack(
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: radius * 0.5,
            height: radius * 0.5,
            decoration: BoxDecoration(
              color: AppColors.online,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
