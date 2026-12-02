import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:many_hands/data/api.dart' show conversationIdFor;
import 'package:many_hands/logic/ai_catalog.dart';
import 'package:many_hands/logic/dates.dart';
import 'package:many_hands/logic/text.dart';
import 'package:many_hands/models.dart';

TaskItem task(String id, String issueId, {String status = 'todo', String? assigneeId, String? due, String title = 'T', String description = ''}) =>
    TaskItem(id: id, issueId: issueId, title: title, description: description, status: status, assigneeId: assigneeId, createdBy: 'u1', dueDate: due);

void main() {
  group('issue health', () {
    test('labels follow how many tasks still need someone', () {
      expect(issueHealth([]).label, 'No tasks');
      expect(issueHealth([task('a', 'i'), task('b', 'i')]).label, 'No tasks covered');
      expect(issueHealth([task('a', 'i', assigneeId: 'u')]).label, 'All tasks covered');
      expect(issueHealth([task('a', 'i', assigneeId: 'u'), task('b', 'i')]).label, 'Most tasks covered');
      expect(issueHealth([task('a', 'i', assigneeId: 'u'), task('b', 'i'), task('c', 'i')]).label, 'Few tasks covered');
    });
    test('sentences', () {
      expect(healthSentence(issueHealth([task('a', 'i', assigneeId: 'u'), task('b', 'i')])), 'Half the tasks have someone. 1 still needs a person.');
      expect(healthSentence(issueHealth([])), 'No tasks yet. Add the first one.');
    });
  });

  group('dates', () {
    final now = DateTime(2026, 12, 1, 15);
    test('overdue only when past due and not finished', () {
      expect(isOverdue('2026-11-30', 'todo', now), isTrue);
      expect(isOverdue('2026-11-30', 'done', now), isFalse);
      expect(isOverdue('2026-12-01', 'todo', now), isFalse);
      expect(isOverdue(null, 'todo', now), isFalse);
    });
    test('friendly due labels', () {
      expect(formatDue('2026-12-01', now), 'Today');
      expect(formatDue('2026-12-02', now), 'Tomorrow');
      expect(formatDue('2026-11-30', now), 'Yesterday');
    });
    test('dated items first, soonest first, undated keep their order', () {
      final sorted = sortBySoonestDue(['x', '2026-12-05', 'y', '2026-12-01'], (s) => s.startsWith('2') ? s : null);
      expect(sorted, ['2026-12-01', '2026-12-05', 'x', 'y']);
    });
    test('month grid is whole weeks, Sunday to Saturday', () {
      final days = monthDays(DateTime(2026, 12));
      expect(days.length % 7, 0);
      expect(days.first.weekday, DateTime.sunday);
      expect(days.last.weekday, DateTime.saturday);
      expect(days.any((d) => d.month == 12 && d.day == 31), isTrue);
    });
  });

  group('search filters', () {
    final members = [
      Member(id: '1', name: 'Maya Okafor', email: 'maya@x.com', phone: '(612) 555-0101'),
      Member(id: '2', name: 'Daniel Reyes', email: 'dan@x.com', phone: '(612) 555-0102'),
    ];
    test('members match by name, email, or phone digits', () {
      expect(filterMembers(members, 'maya').map((m) => m.id), ['1']);
      expect(filterMembers(members, '5550102').map((m) => m.id), ['2']);
      expect(filterMembers(members, '555-01').length, 2);
      expect(filterMembers(members, '').length, 2);
    });
    test('issues filter by view and every word', () {
      final issues = [
        Issue(id: 'a', title: 'Winter coat drive', description: 'kids', status: 'open', ownerId: '1'),
        Issue(id: 'b', title: 'Food shelf', description: '', status: 'resolved', ownerId: '1'),
      ];
      expect(filterIssues(issues).map((i) => i.id), ['a']);
      expect(filterIssues(issues, view: 'resolved').map((i) => i.id), ['b']);
      expect(filterIssues(issues, view: 'all', search: 'coat KIDS').map((i) => i.id), ['a']);
    });
  });

  group('phone and dictation text', () {
    test('phone formats as you type', () {
      expect(formatPhone('6125'), '(612) 5');
      expect(formatPhone('16125550101'), '(612) 555-0101');
      expect(isValidPhone('(612) 555-0101'), isTrue);
    });
    test('spoken words join typed text sensibly', () {
      expect(appendSpeech('', 'bring two tables'), 'Bring two tables');
      expect(appendSpeech('Bring chairs', 'and two tables'), 'Bring chairs and two tables');
      expect(appendSpeech('Done.  ', 'next we paint'), 'Done. Next we paint');
      expect(appendSpeech('abc', '   '), 'abc');
      expect(appendSpeech('12345', 'six seven', 10), '12345 six ');
    });
    test('conversation ids are the two uids, sorted', () {
      expect(conversationIdFor('b', 'a'), 'a~b');
      expect(conversationIdFor('a', 'b'), 'a~b');
    });
  });

  group('AI search catalog', () {
    final members = [Member(id: 'u1', name: 'Maya Okafor', email: '', phone: ''), Member(id: 'u2', name: 'Daniel Reyes', email: '', phone: '')];
    final issues = [
      Issue(id: 'a', title: 'Winter coat drive', description: 'Coats for kids', status: 'open', dueDate: '2026-12-12', ownerId: 'u1'),
      Issue(id: 'b', title: 'Food shelf restocking', description: '', status: 'in_progress', ownerId: 'gone'),
    ];
    final tasks = [
      task('t1', 'a', title: 'Sort coats', description: 'By size', due: '2026-12-05'),
      task('t2', 'b', title: 'Pick up donations', status: 'doing', assigneeId: 'u2'),
      task('t3', 'deleted', title: 'Orphan', assigneeId: 'u1'),
    ];

    test('uses short keys and the same format as the website', () {
      final c = buildCatalog(members: members, issues: issues, tasks: tasks, meId: 'u2');
      expect(c.meKey, 'M2');
      expect(c.text, contains('M1 | Maya Okafor | 1 unfinished tasks'));
      expect(c.text, contains('M2 | Daniel Reyes (the person searching)'));
      expect(c.text, contains('I1 | Winter coat drive | open | due 2026-12-12 | owner M1 | 1 tasks, 1 unclaimed | Coats for kids'));
      expect(c.text, contains('I2 | Food shelf restocking | in_progress | no due date | owner former member'));
      expect(c.text, contains('T1 | I1 | Sort coats | todo | unclaimed | due 2026-12-05'));
      expect(c.text, isNot(contains('Orphan')));
      expect(c.text, isNot(contains('u1')));
    });

    test('results map back in order, dropping unknown and repeated keys', () {
      final c = buildCatalog(members: members, issues: issues, tasks: tasks, meId: 'u1');
      final r = resolveResults(
          jsonEncode({'answer': '  One task needs someone. ', 'issueKeys': ['I2', 'I9', 'i2', 'I1'], 'taskKeys': ['t1'], 'memberKeys': 'M1'}), c);
      expect(r.answer, 'One task needs someone.');
      expect(r.issues.map((i) => i.id), ['b', 'a']);
      expect(r.tasks.map((t) => t.id), ['t1']);
      expect(r.members, isEmpty);
    });

    test('a broken reply gives an empty result', () {
      final c = buildCatalog(members: members, issues: issues, tasks: tasks, meId: 'u1');
      final r = resolveResults('not json', c);
      expect(r.answer, '');
      expect(r.count, 0);
    });
  });
}
