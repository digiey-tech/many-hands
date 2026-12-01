import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config.dart';
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../ui/nav.dart';
import '../ui/widgets.dart';

/// Search and calendar buttons, shown in the top bar of the main tabs.
List<Widget> topActions(BuildContext context) => [
      IconButton(tooltip: 'AI search', icon: const Icon(Icons.auto_awesome), onPressed: () => openSearch(context)),
      IconButton(tooltip: 'Calendar', icon: const Icon(Icons.calendar_month_outlined), onPressed: () => openCalendar(context)),
    ];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onShowIssues});
  final VoidCallback onShowIssues;

  String _partOfDay(DateTime now) => now.hour < 12 ? 'morning' : now.hour < 18 ? 'afternoon' : 'evening';

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final now = DateTime.now();
    final part = _partOfDay(now);
    final active = sortBySoonestDue(store.issues.where((i) => i.status != 'resolved'), (i) => i.dueDate);
    final open = sortBySoonestDue(store.openableTasks.where((t) => t.status == 'todo' && t.assigneeId == null), (t) => t.dueDate);
    final mine = store.myUnfinishedTasks();
    final overdue = mine.where((t) => isOverdue(t.dueDate, t.status)).length;

    return Scaffold(
      appBar: AppBar(title: const Text(communityName, style: TextStyle(fontSize: 15)), actions: topActions(context)),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        PageHeader(
          eyebrow: '${DateFormat('EEEE').format(now)} $part',
          title: 'Good $part, ${firstName(store.member!.name)}.',
          lede: open.isNotEmpty ? "Glad you're here. A few tasks are still looking for someone." : "Glad you're here. Every open task has someone right now.",
          children: [
            const SizedBox(height: 16),
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(onPressed: () => openSearch(context), icon: const Icon(Icons.auto_awesome), label: const Text('Ask AI search')),
              OutlinedButton(onPressed: onShowIssues, child: const Text('All issues')),
            ]),
          ],
        ),
        if (mine.isNotEmpty) ...[
          SectionTitle('Your tasks.', subtitle: '${mine.length} on your plate${overdue > 0 ? ', $overdue overdue' : ''}. Soonest due first.'),
          CardColumn(children: [for (final t in mine) TaskCard(task: t, showIssue: true)]),
        ],
        SectionTitle('Tasks that need someone.', count: open.length, subtitle: "Take one and it's assigned to you."),
        if (open.isEmpty)
          const EmptyNote('Nothing is waiting for someone right now.')
        else
          CardColumn(children: [for (final t in open) TaskCard(task: t, showIssue: true)]),
        SectionTitle("What we're working on.", subtitle: plural(active.length, 'active issue')),
        if (active.isEmpty)
          const EmptyNote('No active issues.')
        else
          CardColumn(children: [for (final i in active) IssueCard(issue: i)]),
      ]),
    );
  }
}
