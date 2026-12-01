// Due dates are calendar days stored as 'YYYY-MM-DD', so they never shift with time zones.
import 'package:intl/intl.dart';

String _pad(int n) => n.toString().padLeft(2, '0');

String toISODate(DateTime date) => '${date.year}-${_pad(date.month)}-${_pad(date.day)}';

String todayISO([DateTime? now]) => toISODate(now ?? DateTime.now());

DateTime parseLocal(String iso) {
  final parts = iso.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

bool isISODate(String? value) => value != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value);

const _finished = {'done', 'resolved'};

/// Works for tasks and issues: a done task or a resolved issue is never overdue.
bool isOverdue(String? dueDate, String status, [DateTime? now]) =>
    dueDate != null && dueDate.isNotEmpty && dueDate.compareTo(todayISO(now)) < 0 && !_finished.contains(status);

String formatDue(String iso, [DateTime? now]) {
  final date = parseLocal(iso);
  final today = parseLocal(todayISO(now));
  final days = date.difference(today).inHours / 24;
  final rounded = days.round();
  if (rounded == 0) return 'Today';
  if (rounded == 1) return 'Tomorrow';
  if (rounded == -1) return 'Yesterday';
  return date.year == today.year ? DateFormat('EEE, MMM d').format(date) : DateFormat('EEE, MMM d, y').format(date);
}

/// Dated items first, soonest first. Undated items keep their order (List.sort isn't stable, so callers use [sortBySoonestDue]).
int compareDue(String? a, String? b) {
  final hasA = a != null && a.isNotEmpty;
  final hasB = b != null && b.isNotEmpty;
  if (hasA && hasB) return a.compareTo(b);
  if (hasA) return -1;
  if (hasB) return 1;
  return 0;
}

/// Stable sort by due date.
List<T> sortBySoonestDue<T>(Iterable<T> items, String? Function(T) dueOf) {
  final indexed = items.toList().asMap().entries.toList();
  indexed.sort((x, y) {
    final c = compareDue(dueOf(x.value), dueOf(y.value));
    return c != 0 ? c : x.key.compareTo(y.key);
  });
  return indexed.map((e) => e.value).toList();
}

/// 'Today, 3:04 PM' style timestamps for comments and messages.
String formatWhen(DateTime? date, [DateTime? now]) {
  if (date == null) return 'Just now';
  final current = now ?? DateTime.now();
  final time = DateFormat('h:mm a').format(date);
  final days = DateTime(current.year, current.month, current.day)
      .difference(DateTime(date.year, date.month, date.day))
      .inDays;
  if (days == 0) return 'Today, $time';
  if (days == 1) return 'Yesterday, $time';
  return '${DateFormat('MMM d').format(date)}, $time';
}

/// Every day shown on a month calendar: whole weeks, Sunday to Saturday.
List<DateTime> monthDays(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final start = DateTime(first.year, first.month, 1 - (first.weekday % 7));
  final end = DateTime(last.year, last.month, last.day + (6 - last.weekday % 7));
  final days = <DateTime>[];
  for (var d = start; !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) {
    days.add(d);
  }
  return days;
}
