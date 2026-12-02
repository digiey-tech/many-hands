import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/store.dart';
import '../logic/dates.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class _Entry {
  _Entry.issue(Issue this.issue) : task = null;
  _Entry.task(TaskItem this.task, Issue this.issue);
  final Issue? issue;
  final TaskItem? task;
  bool get isTask => task != null;
  String get title => task?.title ?? issue!.title;
  String get status => task?.status ?? issue!.status;
  String? get dueDate => task?.dueDate ?? issue!.dueDate;
}

/// Every issue and task with a due date, on a month grid. Tap a day to see what's due.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late String _selected = todayISO();

  Map<String, List<_Entry>> _byDay(AppStore store) {
    final byDay = <String, List<_Entry>>{};
    for (final issue in store.issues) {
      if (issue.dueDate != null) byDay.putIfAbsent(issue.dueDate!, () => []).add(_Entry.issue(issue));
    }
    for (final task in store.tasks) {
      final issue = store.issueById(task.issueId);
      if (issue != null && task.dueDate != null) byDay.putIfAbsent(task.dueDate!, () => []).add(_Entry.task(task, issue));
    }
    return byDay;
  }

  void _showMonth(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        final today = DateTime.now();
        _selected = (_month.year == today.year && _month.month == today.month) ? todayISO() : toISODate(_month);
      });

  Color _dotColor(BuildContext context, _Entry e) {
    final t = Tones.of(context);
    if (isOverdue(e.dueDate, e.status)) return t.risk.fg;
    if (e.status == 'done' || e.status == 'resolved') return t.muted;
    return e.isTask ? t.covered.fg : t.open.fg;
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    final scheme = Theme.of(context).colorScheme;
    final byDay = _byDay(store);
    final days = monthDays(_month);
    final today = todayISO();
    final dayEntries = byDay[_selected] ?? const <_Entry>[];

    return Scaffold(
      appBar: pageBar(context, selfKey: 'calendar', selfLabel: 'Calendar', title: const Text('Calendar')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        const PageHeader(title: 'Calendar.', lede: "Every issue and task with a due date. Tap a day to see what's due."),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(DateFormat('MMMM y').format(_month), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              ),
            ),
            IconButton(tooltip: 'Previous month', onPressed: () => _showMonth(-1), icon: const Icon(Icons.chevron_left)),
            TextButton(
              onPressed: () => setState(() {
                _month = DateTime(DateTime.now().year, DateTime.now().month);
                _selected = today;
              }),
              child: const Text('Today'),
            ),
            IconButton(tooltip: 'Next month', onPressed: () => _showMonth(1), icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.85,
            children: [
              for (final wd in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Center(child: Text(wd, style: TextStyle(color: tones.muted, fontWeight: FontWeight.w600))),
              for (final d in days)
                () {
                  final iso = toISODate(d);
                  final entries = byDay[iso] ?? const <_Entry>[];
                  final inMonth = d.month == _month.month;
                  final selected = iso == _selected;
                  final isToday = iso == today;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: '${DateFormat('EEEE, MMMM d').format(d)}${entries.isEmpty ? '' : ', ${entries.length} due'}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _selected = iso;
                        if (!inMonth) _month = DateTime(d.year, d.month);
                      }),
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: selected ? scheme.primary : (isToday ? tones.accentTone.bg : null),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('${d.day}',
                              style: TextStyle(
                                fontWeight: isToday || selected ? FontWeight.w700 : FontWeight.w400,
                                color: selected ? scheme.onPrimary : (inMonth ? null : tones.muted.withValues(alpha: 0.5)),
                              )),
                          const SizedBox(height: 4),
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            for (final e in entries.take(3))
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(color: selected ? scheme.onPrimary : _dotColor(context, e), shape: BoxShape.circle),
                              ),
                          ]),
                        ]),
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
        SectionTitle(DateFormat('EEEE, MMMM d').format(parseLocal(_selected)), count: dayEntries.length),
        if (dayEntries.isEmpty)
          const EmptyNote('Nothing is due this day.')
        else
          CardColumn(children: [
            for (final e in dayEntries)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  title: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      ToneBadge(e.isTask ? 'Task' : 'Issue', e.isTask ? tones.todo : tones.open),
                      StatusBadge(e.status),
                      if (isOverdue(e.dueDate, e.status)) ToneBadge('Overdue', tones.risk),
                    ]),
                  ),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: scheme.onSurface)),
                    Text(e.isTask
                        ? 'Part of ${e.issue!.title} · ${e.task!.assigneeId != null ? 'Assigned to ${store.who(e.task!.assigneeId)}' : 'No one yet'}'
                        : 'Owner: ${store.who(e.issue!.ownerId)}'),
                  ]),
                  onTap: () => e.isTask ? openTask(context, e.issue!.id, e.task!.id) : openIssue(context, e.issue!.id),
                ),
              ),
          ]),
      ]),
    );
  }
}
