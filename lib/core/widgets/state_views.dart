import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class StateView extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.iconColor = AppColors.primary,
    this.actionLabel,
    this.onAction,
  });

  factory StateView.noChats({VoidCallback? onStart}) => StateView(
    icon: Icons.chat_bubble_outline,
    title: 'No Chats Yet',
    message:
        'Your inbox is empty. Start a new conversation with your teammates to get things moving.',
    actionLabel: 'Start Chatting',
    onAction: onStart,
  );

  factory StateView.noResults() => const StateView(
    icon: Icons.search_off,
    title: 'No Results',
    message:
        "We couldn't find anyone matching your search criteria. Try searching for someone else.",
  );

  factory StateView.connectionLost({VoidCallback? onRetry}) => StateView(
    icon: Icons.wifi_off,
    iconColor: AppColors.danger,
    title: 'Connection Lost',
    message:
        'Check your internet settings and try again to sync your messages.',
    actionLabel: 'Retry',
    onAction: onRetry,
  );

  factory StateView.maintenance() => const StateView(
    icon: Icons.build_circle_outlined,
    title: 'Maintenance',
    message: "We're undergoing scheduled maintenance. Back in a few minutes.",
  );

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: iconColor.withValues(alpha: 0.12),
              child: Icon(icon, size: 36, color: iconColor),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}
