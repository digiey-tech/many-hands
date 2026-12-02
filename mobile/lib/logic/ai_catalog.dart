// The parts of AI search that don't talk to the model, so they can be unit tested.
// The model sees short keys (M1, I1, T1) instead of Firestore ids: fewer tokens, and anything
// it makes up simply fails to resolve and is dropped. Same format as the website's ai-search-core.js.
import 'dart:convert';

import '../models.dart';

String _clip(String text, int max) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return clean.length > max ? '${clean.substring(0, max - 1)}…' : clean;
}

class Catalog {
  Catalog(this.text, this.meKey, this.memberByKey, this.issueByKey, this.taskByKey);
  final String text;
  final String? meKey;
  final Map<String, Member> memberByKey;
  final Map<String, Issue> issueByKey;
  final Map<String, TaskItem> taskByKey;
}

Catalog buildCatalog({required List<Member> members, required List<Issue> issues, required List<TaskItem> tasks, required String meId}) {
  final keys = <String, String>{};
  final memberByKey = <String, Member>{};
  final issueByKey = <String, Issue>{};
  final taskByKey = <String, TaskItem>{};

  for (var i = 0; i < members.length; i++) {
    keys[members[i].id] = 'M${i + 1}';
    memberByKey['M${i + 1}'] = members[i];
  }
  for (var i = 0; i < issues.length; i++) {
    keys[issues[i].id] = 'I${i + 1}';
    issueByKey['I${i + 1}'] = issues[i];
  }
  // Tasks left behind by a deleted issue can't be opened, so they aren't searchable.
  final live = tasks.where((t) => issueByKey.values.any((i) => i.id == t.issueId)).toList();
  for (var i = 0; i < live.length; i++) {
    taskByKey['T${i + 1}'] = live[i];
  }

  int holding(String id) => tasks.where((t) => t.assigneeId == id && t.status != 'done').length;

  final lines = <String>[
    'MEMBERS (key | name | unfinished tasks held)',
    for (final e in memberByKey.entries)
      '${e.key} | ${e.value.name}${e.value.id == meId ? ' (the person searching)' : ''} | ${holding(e.value.id)} unfinished tasks',
    '',
    'ISSUES (key | title | status open/in_progress/resolved | due | owner key | task counts | description)',
    for (final e in issueByKey.entries)
      () {
        final own = tasks.where((t) => t.issueId == e.value.id).toList();
        final unclaimed = own.where((t) => t.assigneeId == null).length;
        return [
          e.key,
          _clip(e.value.title, 120),
          e.value.status,
          e.value.dueDate != null ? 'due ${e.value.dueDate}' : 'no due date',
          'owner ${keys[e.value.ownerId] ?? 'former member'}',
          '${own.length} tasks, $unclaimed unclaimed',
          _clip(e.value.description, 220),
        ].join(' | ');
      }(),
    '',
    'TASKS (key | issue key | title | status todo/doing/done | assignee key or unclaimed | due | description)',
    for (final e in taskByKey.entries)
      [
        e.key,
        keys[e.value.issueId],
        _clip(e.value.title, 120),
        e.value.status,
        e.value.assigneeId != null ? (keys[e.value.assigneeId] ?? 'former member') : 'unclaimed',
        e.value.dueDate != null ? 'due ${e.value.dueDate}' : 'no due date',
        _clip(e.value.description, 140),
      ].join(' | '),
  ];

  return Catalog(lines.join('\n'), keys[meId], memberByKey, issueByKey, taskByKey);
}

class SearchResult {
  SearchResult(this.answer, this.issues, this.tasks, this.members);
  final String answer;
  final List<Issue> issues;
  final List<TaskItem> tasks;
  final List<Member> members;
  int get count => issues.length + tasks.length + members.length;
}

/// Turns the model's JSON into real records, in the model's order, skipping unknown or repeated keys.
SearchResult resolveResults(String? raw, Catalog catalog, [int limit = 12]) {
  Map<String, dynamic> parsed = {};
  try {
    final decoded = jsonDecode(raw ?? '');
    if (decoded is Map<String, dynamic>) parsed = decoded;
  } catch (_) {}

  List<T> pick<T>(Object? list, Map<String, T> byKey) {
    if (list is! List) return [];
    final seen = <String>{};
    final out = <T>[];
    for (final k in list) {
      final key = k.toString().trim().toUpperCase();
      final item = byKey[key];
      if (item != null && seen.add(key)) out.add(item);
      if (out.length == limit) break;
    }
    return out;
  }

  final answer = parsed['answer'];
  return SearchResult(
    answer is String ? answer.trim() : '',
    pick(parsed['issueKeys'], catalog.issueByKey),
    pick(parsed['taskKeys'], catalog.taskByKey),
    pick(parsed['memberKeys'], catalog.memberByKey),
  );
}

String searchInstructions({required String communityName, required String today, required String meName, required String? meKey}) => [
      'You are the search engine inside Many Hands, a volunteer coordination app used by $communityName.',
      'Today is $today. The person searching is $meName ($meKey). "Me", "my" and "I" mean them.',
      'Answer the search using only the community data you are given. Never invent members, issues or tasks.',
      'Match by meaning, not only exact words: "food" matches a food shelf, meals or a potluck; "kids" matches schools, tutoring and toys.',
      "Understand filters in plain language: unclaimed or needs someone, overdue (due before today and not done), due this week, someone's tasks, resolved, and so on.",
      'Return the keys of the matching items, most relevant first, at most 12 of each kind. Leave a list empty when nothing of that kind fits.',
      'answer: one to three short, friendly sentences that directly answer the question, with counts or names when useful.',
      'In the answer, call issue statuses by the names people see: open is "Not started", in_progress is "In progress", resolved is "Resolved".',
      'In the answer, refer to items by their names and titles, never by their keys. If nothing matches, say so plainly and suggest a different search.',
    ].join('\n');
