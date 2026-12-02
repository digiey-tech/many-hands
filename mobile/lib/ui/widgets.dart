// Small building blocks shared by every screen.
import 'dart:async';

import 'package:flutter/material.dart';

import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../models.dart';
import '../services/dictation.dart';
import 'nav.dart';
import 'theme.dart';

// ---- Avatar and badges ----

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.id, required this.name, this.size = 36});
  final String id;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    final initials = words.map((w) => w[0].toUpperCase()).join();
    final hash = id.codeUnits.fold<int>(0, (sum, c) => sum + c);
    final tone = Tones.of(context).avatars[hash % 5];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle),
        child: Text(initials.isEmpty ? '?' : initials,
            style: TextStyle(color: tone.fg, fontWeight: FontWeight.w700, fontSize: size * 0.36)),
      ),
    );
  }
}

class ToneBadge extends StatelessWidget {
  const ToneBadge(this.label, this.tone, {super.key, this.icon});
  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: tone.fg), const SizedBox(width: 4)],
        Text(label, style: TextStyle(color: tone.fg, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

Tone healthTone(BuildContext context, String label) {
  final t = Tones.of(context);
  return switch (label) { 'All tasks covered' => t.covered, 'Most tasks covered' => t.thin, 'Few tasks covered' => t.risk, 'No tasks covered' => t.risk, 'No tasks' => t.orphan, _ => t.open };
}

IconData healthIcon(String label) => switch (label) {
      'All tasks covered' => Icons.check_circle_outline,
      'Most tasks covered' => Icons.contrast,
      'Few tasks covered' => Icons.warning_amber_rounded,
      'No tasks covered' => Icons.highlight_off,
      'No tasks' => Icons.remove_circle_outline,
      _ => Icons.radio_button_unchecked,
    };

class HealthBadge extends StatelessWidget {
  const HealthBadge(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => ToneBadge(label, healthTone(context, label), icon: healthIcon(label));
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final tone = switch (status) { 'doing' || 'open' => t.open, 'done' || 'resolved' => t.covered, 'in_progress' => t.thin, _ => t.todo };
    return ToneBadge(taskStatusLabels[status] ?? issueStatusLabels[status] ?? status, tone);
  }
}

/// The text says "Overdue", so the warning never depends on color alone.
class DueBadge extends StatelessWidget {
  const DueBadge({super.key, required this.dueDate, required this.status});
  final String? dueDate;
  final String status;
  @override
  Widget build(BuildContext context) {
    if (dueDate == null) return const SizedBox.shrink();
    final when = formatDue(dueDate!);
    final t = Tones.of(context);
    return isOverdue(dueDate, status) ? ToneBadge('Overdue · $when', t.risk) : ToneBadge('Due $when', t.todo);
  }
}

class LockNote extends StatelessWidget {
  const LockNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return Row(children: [
      Icon(Icons.lock_outline, size: 16, color: muted),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: TextStyle(color: muted, fontSize: 14))),
    ]);
  }
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key});
  final String? message;
  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: scheme.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
        child: Text(message!, style: TextStyle(color: scheme.error, fontSize: 15)),
      ),
    );
  }
}

/// A button with an icon and a small text label under it, so it's always clear what it does.
class LabeledAction extends StatelessWidget {
  const LabeledAction({super.key, required this.icon, required this.label, required this.onPressed, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = onPressed == null ? Tones.of(context).muted : (danger ? scheme.error : scheme.onSurface);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---- Layout pieces ----

/// The big heading at the top of a screen: small eyebrow, large title, a sentence under it.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, this.eyebrow, required this.title, this.lede, this.children = const []});
  final String? eyebrow;
  final String title;
  final String? lede;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (eyebrow != null)
          Text(eyebrow!.toUpperCase(), style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.8)),
        const SizedBox(height: 4),
        Semantics(header: true, child: Text(title, style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -0.8))),
        if (lede != null) ...[const SizedBox(height: 8), Text(lede!, style: TextStyle(fontSize: 17, height: 1.4, color: muted))],
        ...children,
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.count, this.trailing, this.subtitle});
  final String title;
  final int? count;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text.rich(TextSpan(children: [
                TextSpan(text: title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                if (count != null) TextSpan(text: '  $count', style: TextStyle(fontSize: 16, color: muted)),
              ])),
            ),
          ),
          ?trailing,
        ]),
        if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: TextStyle(color: muted, fontSize: 15))),
      ]),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Tones.of(context).card, borderRadius: BorderRadius.circular(16)),
          child: Text(text, style: TextStyle(color: Tones.of(context).muted, fontSize: 15)),
        ),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

// ---- Actions: busy state, inline error, confirm ----

/// Runs an async action and tracks its busy and error state for the button that started it.
/// If it takes more than a few seconds, a bar offers "Stop waiting": that frees the button and ignores the
/// outcome (run returns null), though a change already sent may still be saved when it reaches the server.
mixin ActionState<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;
  int _runId = 0;

  /// False once someone has stopped waiting, so a slow save that finishes later doesn't move them elsewhere.
  bool get stillWaiting => busy;

  Future<R?> run<R>(Future<R> Function() action) async {
    final id = ++_runId;
    bool current() => mounted && id == _runId;
    final messenger = ScaffoldMessenger.maybeOf(context);
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? slowBar;
    setState(() {
      busy = true;
      error = null;
    });
    final timer = Timer(const Duration(seconds: 3), () {
      if (!current() || messenger == null) return;
      slowBar = messenger.showSnackBar(SnackBar(
        content: const Text('This is taking longer than usual.'),
        duration: const Duration(minutes: 5),
        action: SnackBarAction(
          label: 'Stop waiting',
          onPressed: () {
            if (current()) {
              setState(() {
                _runId++;
                busy = false;
              });
            }
            messenger.showSnackBar(const SnackBar(
              content: Text('Stopped waiting. If the change reaches the server, it will still be saved.'),
              duration: Duration(seconds: 6),
            ));
          },
        ),
      ));
    });
    try {
      final result = await action();
      return current() ? result : null;
    } catch (e) {
      if (current()) setState(() => error = api.friendlyError(e));
      return null;
    } finally {
      timer.cancel();
      slowBar?.close();
      if (current()) setState(() => busy = false);
    }
  }
}

/// Asks once more before anything is deleted or thrown away. The safe choice has focus.
Future<bool> confirmAction(BuildContext context, String question, {String confirm = 'Delete', String cancel = 'Keep it', bool danger = true}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(question, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      actions: [
        TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

// ---- Text field with a mic: voice-to-text ----

/// A text field with a mic button. Spoken words are added to what's typed, live as you speak.
/// [onSpoken] runs once the speaker stops, with the final text (used by AI search to search right away).
class VoiceTextField extends StatefulWidget {
  const VoiceTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.maxLength,
    this.minLines = 1,
    this.maxLines = 1,
    this.onSpoken,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.micLabel = 'Speak instead of typing',
    this.validator,
    this.autofocus = false,
    this.replaceOnSpeech = false,
    this.keyboardType,
    this.focusNode,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;
  final int? maxLength;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onSpoken;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final String micLabel;
  final FormFieldValidator<String>? validator;
  final bool autofocus;
  /// Search boxes replace their text with what was said, instead of adding to it.
  final bool replaceOnSpeech;
  final TextInputType? keyboardType;

  @override
  State<VoiceTextField> createState() => _VoiceTextFieldState();
}

class _VoiceTextFieldState extends State<VoiceTextField> {
  final _dictation = Dictation.instance;
  String _base = '';

  @override
  void initState() {
    super.initState();
    _dictation.addListener(_changed);
  }

  @override
  void dispose() {
    _dictation.removeListener(_changed);
    if (_dictation.isListeningFor(this)) _dictation.stop();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _toggle() {
    FocusScope.of(context).unfocus();
    _base = widget.replaceOnSpeech ? '' : widget.controller.text;
    _dictation.toggle(
      this,
      onWords: (words, isFinal) {
        final text = appendSpeech(_base, words, widget.maxLength);
        widget.controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
        widget.onChanged?.call(text);
      },
      onDone: () {
        if (widget.controller.text.trim().isNotEmpty && widget.controller.text != _base) {
          widget.onSpoken?.call(widget.controller.text);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final listening = _dictation.isListeningFor(this);
    final scheme = Theme.of(context).colorScheme;
    final mic = Semantics(
      button: true,
      toggled: listening,
      label: listening ? 'Stop listening' : widget.micLabel,
      excludeSemantics: true,
      child: IconButton(
        tooltip: listening ? 'Stop listening' : widget.micLabel,
        onPressed: _toggle,
        style: listening ? IconButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary) : null,
        icon: Icon(listening ? Icons.mic : Icons.mic_none, color: listening ? scheme.onPrimary : scheme.primary),
      ),
    );
    final error = !listening && _dictation.errorOwner == this ? _dictation.error : null;
    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType ?? (widget.maxLines > 1 ? TextInputType.multiline : TextInputType.text),
      textCapitalization: TextCapitalization.sentences,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        alignLabelWithHint: widget.maxLines > 1,
        suffixIcon: mic,
        helperText: listening ? 'Listening… speak now' : null,
        helperStyle: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
        errorText: error,
        errorMaxLines: 3,
      ),
    );
  }
}

// ---- Cards ----

class IssueCard extends StatelessWidget {
  const IssueCard({super.key, required this.issue});
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    final health = issueHealth(store.tasksFor(issue.id));
    final owner = store.who(issue.ownerId);
    final percent = health.total == 0 ? 0.0 : health.assigned / health.total;
    final barColor = switch (health.label) { 'All tasks covered' => tones.covered.fg, 'Most tasks covered' => tones.barThin, 'Few tasks covered' || 'No tasks covered' => tones.risk.fg, _ => tones.orphan.fg };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openIssue(context, issue.id),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              HealthBadge(health.label),
              StatusBadge(issue.status),
              DueBadge(dueDate: issue.dueDate, status: issue.status),
            ]),
            const SizedBox(height: 10),
            Text(issue.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.25)),
            if (issue.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(issue.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: tones.muted, fontSize: 15)),
            ],
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: percent, minHeight: 6, color: barColor, backgroundColor: tones.todo.bg),
            ),
            const SizedBox(height: 8),
            Text('${health.assigned} of ${health.total} ${health.total == 1 ? 'task has' : 'tasks have'} someone · Owner: $owner',
                style: TextStyle(color: tones.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}

/// A task in a list. Unclaimed tasks get a Take button; others say who holds them.
class TaskCard extends StatefulWidget {
  const TaskCard({super.key, required this.task, this.showIssue = false});
  final TaskItem task;
  final bool showIssue;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> with ActionState {
  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    final task = widget.task;
    final mine = task.assigneeId == store.uid;
    final issueTitle = store.issueById(task.issueId)?.title;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: mine ? tones.accentTone.bg : null,
      child: InkWell(
        onTap: () => openTask(context, task.issueId, task.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.showIssue && issueTitle != null)
              Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(issueTitle, style: TextStyle(color: tones.muted, fontSize: 13))),
            Text(task.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(task.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: tones.muted, fontSize: 14)),
            ],
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (mine) ToneBadge('Yours', tones.accentTone) else StatusBadge(task.status),
              if (mine) StatusBadge(task.status),
              DueBadge(dueDate: task.dueDate, status: task.status),
              if (!mine)
                Text(task.assigneeId == null ? 'No one yet' : store.nameOf(task.assigneeId),
                    style: TextStyle(color: tones.muted, fontSize: 13)),
            ]),
            if (task.assigneeId == null) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: busy ? null : () => run(() => api.takeTask(task.id, store.uid)),
                child: Text(busy ? 'Taking…' : 'Take this task'),
              ),
            ],
            ErrorNote(error),
          ]),
        ),
      ),
    );
  }
}

/// Lays cards out one under another with consistent spacing and side gutters.
class CardColumn extends StatelessWidget {
  const CardColumn({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 12), children[i]],
        ]),
      );
}
