import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../logic/text.dart';
import '../main.dart' show themeMode;
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'auth_screens.dart' show PhoneField;
import 'home_screen.dart' show topActions;

// ---- Members directory ----

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});
  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _search = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final members = store.members;
    final query = _search.text.trim();
    final shown = filterMembers(members, query);
    final muted = Tones.of(context).muted;
    return Scaffold(
      appBar: AppBar(title: const Text('Members'), actions: topActions(context)),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        PageHeader(
          eyebrow: communityName,
          title: 'Members.',
          lede: '${members.length} ${members.length == 1 ? 'person' : 'people'} pitching in. Tap anyone to see their profile.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: VoiceTextField(
            controller: _search,
            hint: 'Search by name, email or phone',
            micLabel: 'Search members by voice',
            replaceOnSpeech: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Text(query.isEmpty ? plural(members.length, 'member') : 'Showing ${shown.length} of ${members.length}', style: TextStyle(color: muted)),
        ),
        if (shown.isEmpty && query.isNotEmpty)
          EmptyNote('No members match "$query". Check the spelling, or try part of a name, an email, or a phone number.'),
        for (final m in shown)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            leading: Avatar(id: m.id, name: m.name, size: 46),
            title: Text(m.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            subtitle: Text('${m.email}\n${displayPhone(m.phone)}'),
            isThreeLine: true,
            trailing: m.id == store.uid ? ToneBadge('You', Tones.of(context).accentTone) : const Icon(Icons.chevron_right),
            onTap: () => openMember(context, m.id),
          ),
      ]),
    );
  }
}

// ---- Shared profile pieces ----

class DetailRows extends StatelessWidget {
  const DetailRows({super.key, required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    final hasPhone = phoneDigits(member.phone).length == 10;
    Widget row(String label, String value, {VoidCallback? onTap}) => ListTile(
          dense: true,
          title: Text(label, style: TextStyle(color: tones.muted, fontSize: 15)),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 230),
            child: onTap == null
                ? Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 15))
                : InkWell(
                    onTap: onTap,
                    child: Text(value,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.primary, decoration: TextDecoration.underline)),
                  ),
          ),
        );
    return Container(
      decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        row('Name', member.name),
        row('Email', member.email.isEmpty ? 'Not provided' : member.email,
            onTap: member.email.isEmpty ? null : () => launchUrl(Uri(scheme: 'mailto', path: member.email))),
        row('Phone', hasPhone ? displayPhone(member.phone) : (member.phone.isEmpty ? 'Not provided' : member.phone),
            onTap: hasPhone ? () => launchUrl(Uri(scheme: 'tel', path: '+1${phoneDigits(member.phone)}')) : null),
      ]),
    );
  }
}

List<Widget> _issuesAndTasks(BuildContext context, AppStore store, String memberId, String issuesTitle, String tasksTitle,
    {required String noIssues, required String noTasks}) {
  final theirIssues = store.issues.where((i) => i.ownerId == memberId).toList();
  final theirTasks = sortBySoonestDue(store.openableTasks.where((t) => t.assigneeId == memberId), (t) => t.dueDate);
  return [
    SectionTitle(issuesTitle, count: theirIssues.length),
    if (theirIssues.isEmpty) EmptyNote(noIssues) else CardColumn(children: [for (final i in theirIssues) IssueCard(issue: i)]),
    SectionTitle(tasksTitle, count: theirTasks.length),
    if (theirTasks.isEmpty) EmptyNote(noTasks) else CardColumn(children: [for (final t in theirTasks) TaskCard(task: t, showIssue: true)]),
  ];
}

// ---- Someone else's profile ----

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({super.key, required this.memberId});
  final String memberId;
  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> with ActionState {
  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final member = store.memberById(widget.memberId);
    if (member == null) {
      return Scaffold(
        appBar: pageBar(context, selfKey: 'member:${widget.memberId}', selfLabel: 'Former member', up: tabRootLink(membersTab, 'All members')),
        body: const PageHeader(title: "We can't find that member."),
      );
    }
    final first = firstName(member.name);
    final hasPhone = phoneDigits(member.phone).length == 10;
    return Scaffold(
      appBar: pageBar(context, selfKey: 'member:${member.id}', selfLabel: member.name, title: Text(member.name), up: tabRootLink(membersTab, 'All members')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        const SizedBox(height: 8),
        Center(child: Avatar(id: member.id, name: member.name, size: 96)),
        PageHeader(title: '${member.name}.', lede: 'Member of $communityName', children: [
          const SizedBox(height: 8),
          LockNote('Only $first can edit this profile.'),
        ]),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: DetailRows(member: member)),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(busy ? 'Opening…' : 'Message'),
            onPressed: busy
                ? null
                : () async {
                    final id = await run(() => api.openConversation(store.uid, member.id));
                    if (id != null && context.mounted) openConversation(context, id);
                  },
          ),
          if (hasPhone)
            OutlinedButton.icon(
              icon: const Icon(Icons.call_outlined),
              label: const Text('Call'),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: '+1${phoneDigits(member.phone)}')),
            ),
          if (hasPhone)
            OutlinedButton.icon(
              icon: const Icon(Icons.sms_outlined),
              label: const Text('Text'),
              onPressed: () => launchUrl(Uri(scheme: 'sms', path: '+1${phoneDigits(member.phone)}')),
            ),
          if (member.email.isNotEmpty)
            OutlinedButton.icon(
              icon: const Icon(Icons.mail_outline),
              label: const Text('Email'),
              onPressed: () => launchUrl(Uri(scheme: 'mailto', path: member.email)),
            ),
        ]),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ErrorNote(error)),
        ..._issuesAndTasks(context, store, member.id, "$first's issues.", "$first's tasks.", noIssues: 'No issues yet.', noTasks: 'No tasks yet.'),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text("You can comment on $first's tasks, but only $first can change them.",
              textAlign: TextAlign.center, style: TextStyle(color: Tones.of(context).muted)),
        ),
      ]),
    );
  }
}

// ---- Me ----

class MeScreen extends StatelessWidget {
  const MeScreen({super.key, this.standalone = false});
  /// True when opened from somewhere else (not the Me tab), so it gets a back button.
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final member = store.member!;
    final tones = Tones.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Me'), actions: standalone ? null : topActions(context)),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        const SizedBox(height: 8),
        Center(child: Avatar(id: member.id, name: member.name, size: 96)),
        PageHeader(title: 'Hi, ${firstName(member.name)}.', lede: 'Thanks for pitching in with $communityName.', children: [
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () => openEditProfile(context), icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile')),
        ]),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: DetailRows(member: member)),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(20)),
            child: Column(children: [
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeMode,
                builder: (context, mode, _) => SwitchListTile(
                  title: const Text('Dark mode'),
                  value: mode == ThemeMode.dark || (mode == ThemeMode.system && Theme.of(context).brightness == Brightness.dark),
                  onChanged: (on) => themeMode.value = on ? ThemeMode.dark : ThemeMode.light,
                ),
              ),
              ListTile(leading: const Icon(Icons.calendar_month_outlined), title: const Text('Calendar'), trailing: const Icon(Icons.chevron_right), onTap: () => openCalendar(context)),
              ListTile(leading: const Icon(Icons.auto_awesome), title: const Text('AI search'), trailing: const Icon(Icons.chevron_right), onTap: () => openSearch(context)),
              ListTile(
                leading: const Icon(Icons.keyboard_outlined),
                title: const Text('Keyboard shortcuts'),
                subtitle: const Text('For tablets or phones with a keyboard'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openShortcuts(context),
              ),
            ]),
          ),
        ),
        ..._issuesAndTasks(context, store, member.id, 'My issues.', 'My tasks.',
            noIssues: "You haven't started an issue yet.", noTasks: 'Nothing on your plate. Check Home for open tasks.'),
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
            onPressed: () async {
              if (await confirmAction(context, 'Log out of Many Hands?', confirm: 'Log out', cancel: 'Stay', danger: false)) {
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                await store.logOut();
              }
            },
          ),
        ),
      ]),
    );
  }
}

// ---- Edit profile ----

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> with ActionState {
  final _form = GlobalKey<FormState>();
  late final _member = Store.read(context).member!;
  late final _name = TextEditingController(text: _member.name);
  late final _email = TextEditingController(text: _member.email);
  late final _phone = TextEditingController(text: formatPhone(_member.phone));
  final _password = TextEditingController();
  bool _needsPassword = false;
  String? _notice;

  void _save() {
    if (!_form.currentState!.validate()) return;
    setState(() => _notice = null);
    final user = FirebaseAuth.instance.currentUser!;
    final newEmail = _email.text.trim();
    run(() async {
      var emailSent = false;
      if (newEmail.toLowerCase() != (user.email ?? '').toLowerCase()) {
        try {
          if (_needsPassword) {
            await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: _password.text));
          }
          // The new address has to be confirmed first. The profile catches up after the next login.
          await user.verifyBeforeUpdateEmail(newEmail);
          emailSent = true;
        } on FirebaseAuthException catch (e) {
          if (e.code == 'requires-recent-login') {
            setState(() => _needsPassword = true);
            throw api.AppError('For your security, enter your password to change your email.');
          }
          if (e.code == 'wrong-password' || e.code == 'invalid-credential') throw api.AppError('That password is wrong. Check it for typos and try again. If you\'ve forgotten it, log out and use "Forgot your password?".');
          rethrow;
        }
      }
      await api.updateMember(user.uid, {'name': _name.text.trim(), 'phone': _phone.text.trim(), 'email': user.email});
      if (emailSent) {
        setState(() {
          _needsPassword = false;
          _password.clear();
          _email.text = user.email ?? '';
          _notice = 'Saved. We sent a link to $newEmail. Your email changes after you click it and log in again.';
        });
        return;
      }
      if (mounted && stillWaiting) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    return Scaffold(
      appBar: pageBar(context, selfKey: 'edit-profile', selfLabel: 'Edit profile', title: const Text('Edit profile'), up: tabRootLink(meTab, 'Me')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
          const PageHeader(title: 'Your details.', lede: 'Only you can change these. Other members see them in the directory.'),
          TextFormField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name', counterText: ''),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email', helperText: 'You also use this to log in. It has to be one nobody else uses.'),
            validator: (v) => (v ?? '').trim().contains('@') ? null : "That doesn't look like an email address.",
          ),
          const SizedBox(height: 14),
          PhoneField(controller: _phone),
          if (_needsPassword) ...[
            const SizedBox(height: 14),
            TextFormField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          ],
          ErrorNote(error),
          if (_notice != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: tones.covered.bg, borderRadius: BorderRadius.circular(14)),
              child: Text(_notice!, style: TextStyle(color: tones.covered.fg, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: Text(busy ? 'Saving…' : 'Save'),
          ),
        ]),
      ),
    );
  }
}
