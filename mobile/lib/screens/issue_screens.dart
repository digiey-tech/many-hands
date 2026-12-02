import 'package:flutter/material.dart';

import '../config.dart';
import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'comments.dart';
import 'home_screen.dart' show topActions;

// ---- Issues list ----

class IssuesScreen extends StatefulWidget {
  const IssuesScreen({super.key});
  @override
  State<IssuesScreen> createState() => _IssuesScreenState();
}

class _IssuesScreenState extends State<IssuesScreen> {
  final _search = TextEditingController();
  // Resolved issues are hidden by default so the list shows what still needs work.
  String _view = 'active';

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final issues = store.issues;
    final shown = filterIssues(issues, view: _view, search: _search.text);
    final filtering = _view != 'all' || _search.text.trim().isNotEmpty;
    final muted = Tones.of(context).muted;

    return Scaffold(
      appBar: AppBar(title: const Text('Issues'), actions: topActions(context)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final id = await openIssueForm(context);
          if (id != null && context.mounted) openIssue(context, id);
        },
        icon: const Icon(Icons.add),
        label: const Text('New issue'),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
        const PageHeader(eyebrow: communityName, title: 'Issues.', lede: 'Everything the group is working on right now.'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            VoiceTextField(
              controller: _search,
              hint: 'Search issues',
              micLabel: 'Search issues by voice',
              replaceOnSpeech: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [for (final e in issueViews.entries) ButtonSegment(value: e.key, label: Text(e.value))],
              selected: {_view},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
            const SizedBox(height: 8),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(filtering ? 'Showing ${shown.length} of ${issues.length}' : plural(issues.length, 'issue'), style: TextStyle(color: muted)),
              TextButton(onPressed: () => openSearch(context), child: const Text('Ask a question with AI search')),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          EmptyNote(issues.isEmpty
              ? 'No issues yet. Start the first one.'
              : _search.text.trim().isNotEmpty
                  ? 'No issues match "${_search.text.trim()}".'
                  : 'Nothing to show here.')
        else
          CardColumn(children: [for (final i in shown) IssueCard(issue: i)]),
      ]),
    );
  }
}

// ---- Issue detail ----

class IssueDetailScreen extends StatefulWidget {
  const IssueDetailScreen({super.key, required this.issueId});
  final String issueId;
  @override
  State<IssueDetailScreen> createState() => _IssueDetailScreenState();
}

class _IssueDetailScreenState extends State<IssueDetailScreen> with ActionState {
  final _groupKeys = {for (final g in ['unclaimed', 'todo', 'doing', 'done']) g: GlobalKey()};

  void _scrollTo(String group) {
    final ctx = _groupKeys[group]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final issue = store.issueById(widget.issueId);
    if (issue == null) {
      return Scaffold(
        appBar: pageBar(context, selfKey: 'issue:${widget.issueId}', selfLabel: 'Deleted issue', up: tabRootLink(issuesTab, 'All issues')),
        body: const PageHeader(title: 'This issue is gone.', lede: 'It may have been deleted by its owner.'),
      );
    }
    final tones = Tones.of(context);
    final tasks = store.tasksFor(issue.id);
    final health = issueHealth(tasks);
    final groups = {
      'unclaimed': sortBySoonestDue(tasks.where((t) => t.assigneeId == null), (t) => t.dueDate),
      for (final s in ['todo', 'doing', 'done']) s: sortBySoonestDue(tasks.where((t) => t.assigneeId != null && t.status == s), (t) => t.dueDate),
    };
    final isOwner = issue.ownerId == store.uid;
    final canDelete = isOwner || store.isAdmin;
    final ownerName = store.nameOf(issue.ownerId);
    final started = groups['doing']!.length + groups['done']!.length;

    Future<void> delete() async {
      final question = tasks.isEmpty ? 'Delete this issue for everyone?' : 'Delete this issue and its ${plural(tasks.length, 'task')} for everyone?';
      if (!await confirmAction(context, question)) return;
      final ok = await run(() async {
        await api.deleteIssueWithTasks(issue.id, tasks.map((t) => t.id).toList());
        return true;
      });
      if (ok == true && context.mounted) Navigator.pop(context);
    }

    Widget group(String key, String title, String empty) => Column(
          key: _groupKeys[key],
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(title, count: groups[key]!.length),
            if (groups[key]!.isEmpty) EmptyNote(empty) else CardColumn(children: [for (final t in groups[key]!) TaskCard(task: t)]),
          ],
        );

    return Scaffold(
      appBar: pageBar(
        context,
        selfKey: 'issue:${issue.id}',
        selfLabel: issue.title,
        up: tabRootLink(issuesTab, 'All issues'),
        title: Text(issue.title, overflow: TextOverflow.ellipsis),
        actions: [
          LabeledAction(icon: Icons.edit_outlined, label: 'Edit', onPressed: () => openIssueForm(context, issueId: issue.id)),
          if (canDelete) LabeledAction(icon: Icons.delete_outline, label: 'Delete', danger: true, onPressed: busy ? null : delete),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final id = await openTaskForm(context, issueId: issue.id);
          if (id != null && context.mounted) openTask(context, issue.id, id);
        },
        icon: const Icon(Icons.add_task),
        label: const Text('Add a task'),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
        PageHeader(
          title: '${issue.title.replaceAll(RegExp(r'[.!?]$'), '')}.',
          lede: issue.description.isEmpty ? null : issue.description,
          children: [
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusBadge(issue.status),
              DueBadge(dueDate: issue.dueDate, status: issue.status),
              ActionChip(
                avatar: Avatar(id: issue.ownerId, name: ownerName, size: 24),
                label: Text('Owner: ${isOwner ? 'you' : ownerName}'),
                onPressed: () => openMember(context, issue.ownerId),
              ),
            ]),
            if (store.isAdmin && !isOwner)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('You can delete this as an admin.', style: TextStyle(color: tones.muted, fontSize: 14)),
              ),
            ErrorNote(error),
          ],
        ),
        // How the issue is doing: a ring, a sentence, and three counts.
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: tones.darkBand, borderRadius: BorderRadius.circular(24)),
          child: Column(children: [
            Semantics(
              label: '${health.assigned} of ${plural(health.total, 'task')} have someone',
              excludeSemantics: true,
              child: SizedBox(
                width: 150,
                height: 150,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: health.total == 0 ? 0 : health.assigned / health.total,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      color: const Color(0xFF7FD8B8),
                      backgroundColor: Colors.white12,
                    ),
                  ),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${health.assigned}', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w700)),
                    Text('of ${health.total} have someone', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            HealthBadge(health.label),
            const SizedBox(height: 10),
            Text(healthSentence(health),
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(children: [
              for (final (n, label, target) in [
                (started, 'In progress or finished', 'doing'),
                (groups['todo']!.length, 'To do', 'todo'),
                (groups['unclaimed']!.length, 'Unclaimed', 'unclaimed'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _scrollTo(target),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('$n', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Text("Take a task and it's yours. After that, only you can change it.",
              style: TextStyle(color: Tones.of(context).muted, fontSize: 15)),
        ),
        group('unclaimed', 'Unclaimed', 'Nothing here. Every task has someone.'),
        group('todo', 'To do', 'Nobody is waiting to start.'),
        group('doing', 'In progress', 'Nothing underway yet.'),
        group('done', 'Finished', 'Nothing finished yet.'),
        CommentsSection(
          collection: 'issueComments',
          parentField: 'issueId',
          parentId: issue.id,
          title: 'Discussion',
          placeholder: 'Add to the discussion',
          footnote: 'Everyone can comment. Only the author can edit their comment.',
          adminCanDelete: true,
        ),
      ]),
    );
  }
}

// ---- New / edit issue ----

class IssueFormScreen extends StatefulWidget {
  const IssueFormScreen({super.key, this.issueId});
  final String? issueId;
  @override
  State<IssueFormScreen> createState() => _IssueFormScreenState();
}

class _IssueFormScreenState extends State<IssueFormScreen> with ActionState {
  final _form = GlobalKey<FormState>();
  late final Issue? _issue = Store.read(context).issueById(widget.issueId);
  late final _title = TextEditingController(text: _issue?.title ?? '');
  late final _description = TextEditingController(text: _issue?.description ?? '');
  late String _status = _issue?.status ?? 'open';
  late String? _dueDate = _issue?.dueDate;
  late final _initial = _snapshot();

  bool get _isEdit => widget.issueId != null;

  String _snapshot() => [_title.text.trim(), _description.text.trim(), _status, _dueDate ?? ''].join('\u0000');

  Future<bool> _confirmDiscard() async =>
      _snapshot() == _initial || await confirmAction(context, 'Discard changes?', confirm: 'Discard', cancel: 'Keep editing');

  void _save() {
    if (!_form.currentState!.validate()) return;
    final store = Store.read(context);
    run(() async {
      if (_isEdit) {
        await api.updateIssue(widget.issueId!, {
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'status': _status,
          'dueDate': _dueDate,
        });
        if (mounted && stillWaiting) Navigator.pop(context);
      } else {
        final id = await api.createIssue(store.uid,
            title: _title.text.trim(), description: _description.text.trim(), status: _status, dueDate: _dueDate);
        if (mounted && stillWaiting) Navigator.pop(context, id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    if (_isEdit && _issue == null) return Scaffold(appBar: pageBar(context, selfKey: 'issue-form', selfLabel: 'Edit issue'), body: const PageHeader(title: 'This issue is gone.'));
    final isOwner = !_isEdit || _issue!.ownerId == store.uid;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: pageBar(context, selfKey: 'issue-form', selfLabel: _isEdit ? 'Edit issue' : 'New issue', title: Text(_isEdit ? 'Edit issue' : 'New issue')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            PageHeader(
              title: _isEdit ? 'Edit issue.' : 'New issue.',
              lede: !_isEdit
                  ? 'Start something the group can pitch in on.'
                  : isOwner
                      ? "You started this one, so it's yours to change."
                      : '${firstName(store.nameOf(_issue.ownerId))} started this one. Anyone can edit it.',
            ),
            VoiceTextField(
              controller: _title,
              label: 'Title',
              hint: 'e.g. Spring Coat Drive',
              maxLength: 120,
              micLabel: 'Dictate the title',
              validator: (v) => (v ?? '').trim().isEmpty ? 'Give the issue a title.' : null,
            ),
            const SizedBox(height: 14),
            VoiceTextField(
              controller: _description,
              label: 'Description',
              hint: "What's this about? Where?",
              maxLength: 2000,
              minLines: 4,
              maxLines: 8,
              micLabel: 'Dictate the description',
            ),
            const SizedBox(height: 14),
            DueDateField(value: _dueDate, onChanged: (v) => setState(() => _dueDate = v)),
            const SizedBox(height: 18),
            const Text('Status', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: [for (final e in issueStatusLabels.entries) ButtonSegment(value: e.key, label: Text(e.value))],
              selected: {_status},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Tones.of(context).card, borderRadius: BorderRadius.circular(16)),
              child: Text(
                'Owner: ${isOwner ? '${store.member!.name} (you)' : store.nameOf(_issue.ownerId)}. Everyone can read and edit this issue and add tasks to it. Only the owner can delete it.',
                style: TextStyle(color: Tones.of(context).muted),
              ),
            ),
            ErrorNote(error),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: busy ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(busy ? 'Saving…' : _isEdit ? 'Save changes' : 'Create issue'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// An optional due date with a date picker and a Clear button.
class DueDateField extends StatelessWidget {
  const DueDateField({super.key, required this.value, required this.onChanged, this.clearedNote = false});
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool clearedNote;

  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Due date', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text(value == null ? 'Pick a date' : formatDue(value!)),
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: value != null ? parseLocal(value!) : now,
                firstDate: DateTime(now.year - 5),
                lastDate: DateTime(now.year + 10),
              );
              if (picked != null) onChanged(toISODate(picked));
            },
          ),
        ),
        if (value != null) TextButton(onPressed: () => onChanged(null), child: const Text('Clear date')),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(clearedNote ? 'Due date cleared. Save to keep the change.' : 'Optional.', style: TextStyle(color: muted, fontSize: 13)),
      ),
    ]);
  }
}
