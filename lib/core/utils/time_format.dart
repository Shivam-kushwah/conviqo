import 'package:intl/intl.dart';

String formatListTimestamp(DateTime t) {
  final local = t.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(local.year, local.month, local.day);
  final days = today.difference(that).inDays;
  if (days <= 0) return DateFormat('h:mm a').format(local);
  if (days == 1) return 'Yesterday';
  if (days < 7) return DateFormat('EEE').format(local);
  return DateFormat('MMM d').format(local);
}

String formatBubbleTime(DateTime t) => DateFormat('h:mm a').format(t.toLocal());

String formatDayDivider(DateTime t) {
  final local = t.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(local.year, local.month, local.day);
  final days = today.difference(that).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return DateFormat('MMM d, yyyy').format(local);
}
