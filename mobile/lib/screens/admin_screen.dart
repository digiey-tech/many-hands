import 'package:flutter/material.dart';

import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Admins can remove members (and let them back in) and delete any issue.
/// Admins themselves are added only in the Firebase console, never from the app.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with ActionState {
  final _admins = api.adminIdsStream();
  final _bans = api.bansStream();

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    if (!store.isAdmin) return Scaffold(appBar: pageBar(context, selfKey: 'admin', selfLabel: 'Admin', up: tabRootLink(meTab, 'Me')), body: const PageHeader(title: 'Admins only.'));
    final tones = Tones.of(context);
    return Scaffold(
      appBar: pageBar(context, selfKey: 'admin', selfLabel: 'Admin', title: const Text('Admin'), up: tabRootLink(meTab, 'Me')),
      body: StreamBuilder<Set<String>>(
        stream: _admins,
        builder: (context, adminSnap) {
          final adminIds = adminSnap.data ?? const <String>{};
          return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            const PageHeader(
              eyebrow: 'Admin',
              title: 'Keep things tidy.',
              lede: "Remove members who shouldn't be here, and edit or delete any issue. Other admins can't be removed from here.",
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ErrorNote(error)),
            const SectionTitle('Members.'),
            for (final m in store.members)
              () {
                final isSelf = m.id == store.uid;
                final isOtherAdmin = !isSelf && adminIds.contains(m.id);
                final held = store.tasks.where((t) => t.assigneeId == m.id).map((t) => t.id).toList();
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: Avatar(id: m.id, name: m.name, size: 40),
                  title: Text(m.name),
                  subtitle: Text(m.email),
                  onTap: () => openMember(context, m.id),
                  trailing: isSelf
                      ? ToneBadge('You', tones.accentTone)
                      : isOtherAdmin
                          ? ToneBadge('Admin', tones.orphan)
                          : TextButton(
                              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                              onPressed: busy
                                  ? null
                                  : () async {
                                      final q = "Remove ${m.name}? They won't be able to use the app."
                                          '${held.isEmpty ? '' : ' Their ${plural(held.length, 'task')} ${held.length == 1 ? 'goes' : 'go'} back to Unclaimed.'}';
                                      if (await confirmAction(context, q, confirm: 'Kick', cancel: 'Cancel')) {
                                        run(() => api.kickMember(store.uid, m, held));
                                      }
                                    },
                              child: const Text('Kick'),
                            ),
                );
              }(),
            const SectionTitle('Removed.'),
            StreamBuilder<List<Ban>>(
              stream: _bans,
              builder: (context, snap) {
                if (snap.hasError) return EmptyNote("The list of removed members couldn't load. ${api.friendlyError(snap.error!)}");
                if (!snap.hasData) return const EmptyNote('Loading…');
                if (snap.data!.isEmpty) return const EmptyNote('Nobody has been removed.');
                return Column(children: [
                  for (final b in snap.data!)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      leading: Avatar(id: b.id, name: b.name, size: 40),
                      title: Text(b.name.isEmpty ? 'Unknown member' : b.name),
                      subtitle: Text('${b.email}\nRemoved ${formatWhen(b.createdAt).toLowerCase()}'),
                      isThreeLine: true,
                      trailing: TextButton(onPressed: busy ? null : () => run(() => api.unbanMember(b)), child: const Text('Let back in')),
                    ),
                ]);
              },
            ),
            const SectionTitle('All issues.'),
            for (final i in store.issues)
              () {
                final taskIds = store.tasksFor(i.id).map((t) => t.id).toList();
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: Text(i.title),
                  subtitle: Text('By ${store.who(i.ownerId)} · ${plural(taskIds.length, 'task')}'),
                  onTap: () => openIssue(context, i.id),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    LabeledAction(icon: Icons.edit_outlined, label: 'Edit', onPressed: () => openIssueForm(context, issueId: i.id)),
                    LabeledAction(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      danger: true,
                      onPressed: busy
                          ? null
                          : () async {
                              final q = taskIds.isEmpty ? 'Delete this issue for everyone?' : 'Delete this issue and its ${plural(taskIds.length, 'task')} for everyone?';
                              if (await confirmAction(context, q)) run(() => api.deleteIssueWithTasks(i.id, taskIds));
                            },
                    ),
                  ]),
                );
              }(),
          ]);
        },
      ),
    );
  }
}
