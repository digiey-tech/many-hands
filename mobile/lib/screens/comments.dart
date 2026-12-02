// Comments on a task ('comments' / taskId) or on an issue as a whole ('issueComments' / issueId).
import 'package:flutter/material.dart';

import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class CommentsSection extends StatefulWidget {
  const CommentsSection({
    super.key,
    required this.collection,
    required this.parentField,
    required this.parentId,
    required this.title,
    required this.placeholder,
    required this.footnote,
    this.adminCanDelete = false,
  });

  final String collection;
  final String parentField;
  final String parentId;
  final String title;
  final String placeholder;
  final String footnote;
  final bool adminCanDelete;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> with ActionState {
  final _draft = TextEditingController();
  late final Stream<List<Comment>> _stream = api.commentsFor(widget.collection, widget.parentField, widget.parentId);

  void _post() {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    final uid = Store.read(context).uid;
    run(() async {
      await api.addComment(widget.collection, widget.parentField, uid, widget.parentId, text);
      _draft.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(24)),
      child: StreamBuilder<List<Comment>>(
        stream: _stream,
        builder: (context, snap) {
          final comments = snap.data ?? const <Comment>[];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (snap.hasError) ErrorNote("The comments couldn't load. ${api.friendlyError(snap.error!)}"),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: Semantics(header: true, child: Text(widget.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)))),
              Text(plural(comments.length, 'comment'), style: TextStyle(color: tones.muted)),
            ]),
            const SizedBox(height: 12),
            for (final c in comments) ...[
              _CommentTile(comment: c, collection: widget.collection, adminCanDelete: widget.adminCanDelete),
              const SizedBox(height: 10),
            ],
            VoiceTextField(
              controller: _draft,
              hint: widget.placeholder,
              maxLength: api.maxMessageLength,
              minLines: 1,
              maxLines: 4,
              micLabel: 'Dictate a comment',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: busy || _draft.text.trim().isEmpty ? null : _post, child: const Text('Post')),
            ),
            ErrorNote(error),
            const SizedBox(height: 6),
            Text(widget.footnote, style: TextStyle(color: tones.muted, fontSize: 13)),
          ]);
        },
      ),
    );
  }
}

class _CommentTile extends StatefulWidget {
  const _CommentTile({required this.comment, required this.collection, required this.adminCanDelete});
  final Comment comment;
  final String collection;
  final bool adminCanDelete;
  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile> with ActionState {
  bool _editing = false;
  late final _text = TextEditingController(text: widget.comment.text);

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final c = widget.comment;
    final mine = c.authorId == store.uid;
    final canDelete = mine || (widget.adminCanDelete && store.isAdmin);
    final name = store.nameOf(c.authorId);
    final muted = Tones.of(context).muted;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          GestureDetector(onTap: () => openMember(context, c.authorId), child: Avatar(id: c.authorId, name: name, size: 32)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name${mine ? ' (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(formatWhen(c.createdAt), style: TextStyle(color: muted, fontSize: 12)),
            ]),
          ),
          if (!_editing && (mine || canDelete))
            PopupMenuButton<String>(
              tooltip: 'Comment options',
              onSelected: (v) async {
                if (v == 'edit') {
                  _text.text = c.text;
                  setState(() => _editing = true);
                } else if (await confirmAction(context, 'Delete this comment?')) {
                  run(() => api.deleteComment(widget.collection, c.id));
                }
              },
              itemBuilder: (_) => [
                if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
        ]),
        const SizedBox(height: 8),
        if (_editing) ...[
          VoiceTextField(controller: _text, maxLength: api.maxMessageLength, minLines: 2, maxLines: 6, micLabel: 'Dictate'),
          Row(children: [
            FilledButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                        if (_text.text.trim().isEmpty) throw api.AppError('The comment is empty. Type something, or tap Cancel to keep the old text.');
                        await api.updateComment(widget.collection, c.id, _text.text.trim());
                        setState(() => _editing = false);
                      }),
              child: const Text('Save'),
            ),
            TextButton(onPressed: () => setState(() => _editing = false), child: const Text('Cancel')),
          ]),
        ] else
          Text(c.text, style: const TextStyle(fontSize: 16, height: 1.45)),
        ErrorNote(error),
      ]),
    );
  }
}
