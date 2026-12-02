// Small pure helpers shared by screens: health labels, search filters, phone numbers, dictation text.
import '../models.dart';

// ---- Issue health, computed from an issue's tasks. Text is always shown, never color alone. ----

class Health {
  const Health(this.label, this.total, this.assigned, this.unassigned);
  final String label;
  final int total;
  final int assigned;
  final int unassigned;
}

Health issueHealth(List<TaskItem> tasks) {
  final total = tasks.length;
  final unassigned = tasks.where((t) => t.assigneeId == null).length;
  final assigned = total - unassigned;
  String label;
  if (total == 0) {
    label = 'No tasks';
  } else if (assigned == 0) {
    label = 'No tasks covered';
  } else if (unassigned == 0) {
    label = 'All tasks covered';
  } else if (unassigned > total / 2) {
    label = 'Few tasks covered';
  } else {
    label = 'Most tasks covered';
  }
  return Health(label, total, assigned, unassigned);
}

String healthSentence(Health h) {
  if (h.label == 'No tasks') return 'No tasks yet. Add the first one.';
  if (h.label == 'All tasks covered') return 'Every task has someone.';
  final left = '${h.unassigned} still ${h.unassigned == 1 ? 'needs' : 'need'} a person.';
  if (h.label == 'No tasks covered') return 'Nobody has taken a task yet. $left';
  if (h.label == 'Few tasks covered') return 'Most tasks need someone. $left';
  return '${h.unassigned * 2 == h.total ? 'Half the' : 'Most'} tasks have someone. $left';
}

// ---- Search filters: every word must match, case-insensitive. ----

List<String> _words(String search) =>
    search.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

const issueViews = {'active': 'Active', 'resolved': 'Resolved', 'all': 'All'};

List<Issue> filterIssues(List<Issue> issues, {String view = 'active', String search = ''}) {
  final words = _words(search);
  return issues.where((issue) {
    if (view == 'active' && issue.status == 'resolved') return false;
    if (view == 'resolved' && issue.status != 'resolved') return false;
    final text = '${issue.title} ${issue.description}'.toLowerCase();
    return words.every(text.contains);
  }).toList();
}

String _digitsOf(String? value) => (value ?? '').replaceAll(RegExp(r'\D'), '');

/// Member search over name, email and phone. A word of only digits and phone punctuation also matches by digits.
List<Member> filterMembers(List<Member> members, String search) {
  final words = _words(search);
  if (words.isEmpty) return members;
  return members.where((m) {
    final text = '${m.name} ${m.email} ${m.phone}'.toLowerCase();
    final phone = _digitsOf(m.phone);
    return words.every((word) {
      if (text.contains(word)) return true;
      final wordDigits = RegExp(r'^[\d()+\-.]+$').hasMatch(word) ? _digitsOf(word) : '';
      return wordDigits.isNotEmpty && phone.contains(wordDigits);
    });
  }).toList();
}

// ---- Phone numbers, always stored and shown as (555) 123-4567. ----

const phonePlaceholder = '(555) 123-4567';

String phoneDigits(String? value) {
  var d = _digitsOf(value);
  if (d.startsWith('1')) d = d.substring(1);
  return d.length > 10 ? d.substring(0, 10) : d;
}

String formatPhone(String? value) {
  final d = phoneDigits(value);
  if (d.isEmpty) return '';
  if (d.length <= 3) return '($d';
  if (d.length <= 6) return '(${d.substring(0, 3)}) ${d.substring(3)}';
  return '(${d.substring(0, 3)}) ${d.substring(3, 6)}-${d.substring(6)}';
}

bool isValidPhone(String value) => RegExp(r'^\(\d{3}\) \d{3}-\d{4}$').hasMatch(value);

String displayPhone(String? value) => phoneDigits(value).length == 10 ? formatPhone(value) : (value ?? '');

// ---- Dictation ----

/// Adds what was spoken to the end of what's already typed, with a space between,
/// a capital letter at the start of a sentence, and never past the field's limit.
String appendSpeech(String current, String spoken, [int? max]) {
  final words = spoken.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (words.isEmpty) return current;
  final base = current.replaceAll(RegExp(r'\s+$'), '');
  final newSentence = base.isEmpty || RegExp(r'[.!?]$').hasMatch(base);
  final piece = newSentence ? words[0].toUpperCase() + words.substring(1) : words;
  final joined = '$base${base.isEmpty ? '' : ' '}$piece';
  return max != null && joined.length > max ? joined.substring(0, max) : joined;
}

String firstName(String name) => name.trim().split(RegExp(r'\s+')).first;

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';
