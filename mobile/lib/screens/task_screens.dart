import 'package:flutter/material.dart';

import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/text.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'comments.dart';
import 'issue_screens.dart' show DueDateField;

/// Member Workload Indicator: "(1 active task)" or "(3 active tasks)".
String workloadLabel(int count) => '($count active ${count == 1 ? 'task' : 'tasks'})';

// ---- Task detail ----

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.issueId, required this.taskId});
  final String issueId;
  final String taskId;
  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> with ActionState {
  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final task = store.taskById(widget.taskId);
    if (task == null) {
      return Scaffold(appBar: pageBar(context, selfKey: 'task:${widget.taskId}', selfLabel: 'Deleted task', up: tabRootLink(issuesTab, 'All issues')), body: const PageHeader(title: 'This task is gone.', lede: "It's no longer on the board."));
    }
    final tones = Tones.of(context);
    final issue = store.issueById(widget.issueId);
    final mine = task.assigneeId == store.uid;
    final issueOwner = issue?.ownerId == store.uid;
    final assigneeName = task.assigneeId == null ? null : store.nameOf(task.assigneeId);
    // Only the task's creator or its issue's owner can edit or delete it. Holding it only lets you update its status.
    final manages = task.createdBy == store.uid || issueOwner;
    final whoCanEdit = task.createdBy == issue?.ownerId
        ? 'Only ${store.who(task.createdBy)}, who created this task and owns the issue, can edit or delete it.'
        : 'Only the person who created this task (${store.who(task.createdBy)}) or the issue\'s owner (${store.who(issue?.ownerId)}) can edit or delete it.';

    Future<void> delete() async {
      if (!await confirmAction(context, 'Delete this task for everyone?')) return;
      final ok = await run(() async {
        await api.deleteTask(task.id);
        return true;
      });
      if (ok == true && context.mounted) Navigator.pop(context);
    }

    return Scaffold(
      appBar: pageBar(
        context,
        selfKey: 'task:${task.id}',
        selfLabel: task.title,
        // Up goes to the task's own issue; if that's gone, to the list of issues.
        up: issue == null
            ? tabRootLink(issuesTab, 'All issues')
            : UpLink(key: 'issue:${issue.id}', label: 'Issue (${issue.title})', go: (c) => openIssue(c, issue.id)),
        title: const Text('Task'),
        actions: [
          if (manages) LabeledAction(icon: Icons.edit_outlined, label: 'Edit', onPressed: () => openTaskForm(context, issueId: widget.issueId, taskId: task.id)),
          if (manages) LabeledAction(icon: Icons.delete_outline, label: 'Delete', danger: true, onPressed: busy ? null : delete),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [StatusBadge(task.status), DueBadge(dueDate: task.dueDate, status: task.status)]),
            const SizedBox(height: 12),
            Text(task.title, style: const TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
            const SizedBox(height: 16),
            if (task.assigneeId != null)
              ActionChip(
                avatar: Avatar(id: task.assigneeId!, name: assigneeName!, size: 28),
                label: Text('Assigned to ${mine ? 'you' : assigneeName}', style: const TextStyle(fontSize: 15)),
                onPressed: () => openMember(context, task.assigneeId!),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: tones.open.bg, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Expanded(child: Text("No one yet. Take it and it's yours.", style: TextStyle(color: tones.open.fg))),
                  FilledButton(
                    onPressed: busy ? null : () => run(() => api.takeTask(task.id, store.uid)),
                    child: Text(busy ? 'Taking…' : 'Take this task'),
                  ),
                ]),
              ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Description', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(task.description.isEmpty ? 'No description yet.' : task.description, style: const TextStyle(fontSize: 16, height: 1.5)),
                const SizedBox(height: 10),
                InkWell(
                  onTap: issue == null ? null : () => openIssue(context, issue.id),
                  child: Text('Part of ${issue?.title ?? 'this issue'} · created by ${store.nameOf(task.createdBy)}',
                      style: TextStyle(color: tones.muted, fontSize: 13)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            if (mine)
              _OwnerBox(children: [
                const Text('Update status', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: [for (final e in taskStatusLabels.entries) ButtonSegment(value: e.key, label: Text(e.value))],
                  selected: {task.status},
                  showSelectedIcon: false,
                  onSelectionChanged: busy ? null : (s) => run(() => api.updateTask(task.id, {'status': s.first})),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 4, children: [
                  if (manages) TextButton(onPressed: () => openTaskForm(context, issueId: widget.issueId, taskId: task.id), child: const Text('Edit task')),
                  TextButton(
                    onPressed: busy ? null : () => run(() => api.updateTask(task.id, {'assigneeId': null, 'status': 'todo'})),
                    child: const Text('Give it back'),
                  ),
                ]),
                if (!manages) LockNote('You hold this task, so you can update its status or give it back. $whoCanEdit'),
              ]),
            if (manages && !mine)
              _OwnerBox(children: [
                const Text('Assigned to', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: task.assigneeId ?? '',
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Unassigned')),
                    for (final m in store.members)
                      DropdownMenuItem(
                        value: m.id,
                        child: Text('${m.id == store.uid ? '${m.name} (you)' : m.name} ${workloadLabel(store.activeTaskCount(m.id))}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (v) {
                          final id = (v ?? '').isEmpty ? null : v;
                          run(() => api.updateTask(task.id, id != null ? {'assigneeId': id} : {'assigneeId': null, 'status': 'todo'}));
                        },
                ),
                const SizedBox(height: 6),
                Text(issueOwner ? 'You own this issue, so you can edit, reassign or delete its tasks.' : 'You created this task, so you can edit, reassign or delete it.',
                    style: TextStyle(color: tones.muted, fontSize: 13)),
              ]),
            if (!manages && !mine) LockNote(whoCanEdit),
            ErrorNote(error),
          ]),
        ),
        CommentsSection(
          collection: 'comments',
          parentField: 'taskId',
          parentId: task.id,
          title: 'Comments',
          placeholder: 'Add a comment',
          footnote: 'Everyone can comment. Only the author can edit or delete their comment.',
        ),
      ]),
    );
  }
}

class _OwnerBox extends StatelessWidget {
  const _OwnerBox({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Tones.of(context).card, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

// ---- New / edit task ----

class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, required this.issueId, this.taskId});
  final String issueId;
  final String? taskId;
  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> with ActionState {
  final _form = GlobalKey<FormState>();
  late final TaskItem? _task = Store.read(context).taskById(widget.taskId);
  late final _title = TextEditingController(text: _task?.title ?? '');
  late final _description = TextEditingController(text: _task?.description ?? '');
  late String _status = _task?.status ?? 'todo';
  late String _assigneeId = _task?.assigneeId ?? '';
  late String? _dueDate = _task?.dueDate;
  bool _dateCleared = false;
  late final _initial = _snapshot();

  bool get _isEdit => widget.taskId != null;
  String _snapshot() => [_title.text.trim(), _description.text.trim(), _status, _assigneeId, _dueDate ?? ''].join('\u0000');

  void _save() {
    if (!_form.currentState!.validate()) return;
    final store = Store.read(context);
    final unassigned = _assigneeId.isEmpty;
    final values = {
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'assigneeId': unassigned ? null : _assigneeId,
      'dueDate': _dueDate,
      // An unassigned task can't be underway.
      'status': unassigned ? 'todo' : _status,
    };
    run(() async {
      if (_isEdit) {
        await api.updateTask(widget.taskId!, values);
        if (mounted && stillWaiting) Navigator.pop(context);
      } else {
        final id = await api.createTask(
          store.uid,
          issueId: widget.issueId,
          title: values['title'] as String,
          description: values['description'] as String,
          status: values['status'] as String,
          assigneeId: values['assigneeId'],
          dueDate: _dueDate,
        );
        if (mounted && stillWaiting) Navigator.pop(context, id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    // Only the task's creator or the owner of its issue can edit it. Holding it isn't enough.
    final issueOwnerId = store.issueById(widget.issueId)?.ownerId;
    final manages = _task != null && (_task.createdBy == store.uid || issueOwnerId == store.uid);
    if (_isEdit && !manages) {
      return Scaffold(
        appBar: pageBar(context, selfKey: 'task-form', selfLabel: 'Edit task', title: const Text('Edit task')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const PageHeader(title: 'Not yours to edit.'),
          LockNote(_task != null
              ? 'Only ${store.who(_task.createdBy)}, who created this task, or the issue\'s owner, ${store.who(issueOwnerId)}, can edit it.'
              : 'This task is gone.'),
        ]),
      );
    }
    final people = [...store.members]..sort((a, b) => (b.id == store.uid ? 1 : 0) - (a.id == store.uid ? 1 : 0));
    final unassigned = _assigneeId.isEmpty;

    Widget personRow(String value, Widget avatar, String title, String subtitle) => RadioListTile<String>(
          value: value,
          contentPadding: EdgeInsets.zero,
          title: Row(children: [avatar, const SizedBox(width: 12), Expanded(child: Text(title, style: const TextStyle(fontSize: 16)))]),
          subtitle: Padding(padding: const EdgeInsets.only(left: 46), child: Text(subtitle)),
        );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = _snapshot() == _initial || await confirmAction(context, 'Discard changes?', confirm: 'Discard', cancel: 'Keep editing');
        if (ok && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: pageBar(context, selfKey: 'task-form', selfLabel: _isEdit ? 'Edit task' : 'New task', title: Text(_isEdit ? 'Edit task' : 'New task')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            PageHeader(
              title: _isEdit ? 'Edit task.' : 'New task.',
              lede: !_isEdit
                  ? 'Add something the group needs done.'
                  : _task!.createdBy == store.uid
                      ? 'You created this task, so you can change it.'
                      : 'You own this issue, so you can change its tasks.',
            ),
            VoiceTextField(
              controller: _title,
              label: 'Title',
              hint: 'e.g. Bring 2 folding tables',
              maxLength: 120,
              micLabel: 'Dictate the title',
              validator: (v) => (v ?? '').trim().isEmpty ? 'Give the task a title.' : null,
            ),
            const SizedBox(height: 14),
            VoiceTextField(
              controller: _description,
              label: 'Description',
              hint: 'What does this involve? Where?',
              maxLength: 2000,
              minLines: 4,
              maxLines: 8,
              micLabel: 'Dictate the description',
            ),
            const SizedBox(height: 14),
            DueDateField(
              value: _dueDate,
              clearedNote: _dateCleared,
              onChanged: (v) => setState(() {
                _dateCleared = v == null && _dueDate != null;
                _dueDate = v;
              }),
            ),
            const SizedBox(height: 18),
            const Text('Status', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: [for (final e in taskStatusLabels.entries) ButtonSegment(value: e.key, label: Text(e.value))],
              selected: {unassigned ? 'todo' : _status},
              showSelectedIcon: false,
              onSelectionChanged: unassigned ? null : (s) => setState(() => _status = s.first),
            ),
            if (unassigned)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('An unassigned task stays To do until someone takes it.', style: TextStyle(color: tones.muted, fontSize: 13)),
              ),
            const SizedBox(height: 18),
            const Text('Who does it?', style: TextStyle(fontWeight: FontWeight.w600)),
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(20)),
              child: RadioGroup<String>(
                groupValue: _assigneeId,
                onChanged: (v) => setState(() => _assigneeId = v ?? ''),
                child: Column(children: [
                  personRow(
                    '',
                    CircleAvatar(radius: 17, backgroundColor: tones.todo.bg, child: Icon(Icons.person_off_outlined, size: 18, color: tones.muted)),
                    'Unassigned',
                    'Anyone can take it',
                  ),
                  for (final p in people)
                    personRow(
                      p.id,
                      Avatar(id: p.id, name: p.name, size: 34),
                      p.id == store.uid ? '${p.name} (you)' : p.name,
                      workloadLabel(store.activeTaskCount(p.id)),
                    ),
                ]),
              ),
            ),
            if (!unassigned)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LockNote('${_assigneeId == store.uid ? 'You' : firstName(store.nameOf(_assigneeId))} can update its status. Only the task\'s creator and the issue owner can edit or delete it.'),
              ),
            ErrorNote(error),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: busy ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(busy ? 'Saving…' : _isEdit ? 'Save changes' : 'Add task'),
            ),
          ]),
        ),
      ),
    );
  }
}
