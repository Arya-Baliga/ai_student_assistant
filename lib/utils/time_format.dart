const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Formats a timestamp for display: "3:42 PM", "Yesterday, 3:42 PM",
/// "Dec 8, 3:42 PM" (or with the year when it is not the current year).
String formatMessageTime(DateTime time, {DateTime? now}) {
  final local = time.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  final clock = '$hour:$minute $suffix';

  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return clock;
  if (diff == 1) return 'Yesterday, $clock';
  final date = '${_months[local.month - 1]} ${local.day}';
  if (local.year != current.year) return '$date, ${local.year}, $clock';
  return '$date, $clock';
}