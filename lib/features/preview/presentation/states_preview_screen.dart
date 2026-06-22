import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class StatesPreviewScreen extends StatelessWidget {
  const StatesPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.more_vert), onPressed: () {}),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const Text(
            'Conviqo Preview',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Exploring interface states and edge cases.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),

          _StateCard(
            background: AppColors.surface,
            icon: Icons.forum_outlined,
            iconColor: AppColors.primary,
            title: 'No Chats Yet',
            body:
                'Your inbox is empty. Start a new conversation with your teammates to get things moving.',
            action: _CardAction(
              label: 'Start Chatting',
              icon: Icons.add,
              filled: true,
              color: AppColors.primary,
            ),
          ),

          _StateCard(
            background: const Color(0xFFFDECEC),
            icon: Icons.wifi_off,
            iconColor: AppColors.danger,
            title: 'Connection Lost',
            body:
                'Check your internet settings and try again to sync your messages.',
            action: _CardAction(
              label: 'Retry',
              filled: true,
              color: AppColors.danger,
            ),
          ),

          _StateCard(
            background: AppColors.surface,
            icon: Icons.search_off,
            iconColor: AppColors.primary,
            title: 'No Results',
            body: "We couldn't find anyone matching your search criteria.",
            linkText: 'Try searching for someone else',
          ),

          _StateCard(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, Color(0xFF1E3A8A)],
            ),
            icon: Icons.sync,
            iconColor: Colors.white,
            title: 'Always Syncing',
            body:
                'Conviqo keeps your messages safe and available across all your devices instantly.',
            onDark: true,
          ),

          _StateCard(
            background: const Color(0xFFEFF3FA),
            icon: Icons.build_circle_outlined,
            iconColor: AppColors.textSecondary,
            title: 'Maintenance',
            body:
                "We're undergoing scheduled maintenance. Back in a few minutes.",
          ),
        ],
      ),
    );
  }
}

class _CardAction {
  final String label;
  final IconData? icon;
  final bool filled;
  final Color color;
  _CardAction({
    required this.label,
    this.icon,
    this.filled = true,
    this.color = AppColors.primary,
  });
}

class _StateCard extends StatelessWidget {
  final Color? background;
  final Gradient? gradient;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final _CardAction? action;
  final String? linkText;
  final bool onDark;

  const _StateCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    this.background,
    this.gradient,
    this.action,
    this.linkText,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = onDark ? Colors.white : AppColors.textPrimary;
    final bodyColor = onDark
        ? Colors.white.withValues(alpha: 0.85)
        : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: background,
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: onDark
                ? Colors.white.withValues(alpha: 0.18)
                : iconColor.withValues(alpha: 0.12),
            child: Icon(icon, size: 30, color: iconColor),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: bodyColor),
          ),
          if (linkText != null) ...[
            const SizedBox(height: 12),
            Text(
              linkText!,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {},
              style: FilledButton.styleFrom(
                backgroundColor: action!.color,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: action!.icon != null
                  ? Icon(action!.icon, size: 18)
                  : const SizedBox.shrink(),
              label: Text(action!.label),
            ),
          ],
        ],
      ),
    );
  }
}
