import 'package:flutter/material.dart';

import '../config.dart';
import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/ai_catalog.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../services/ai_search.dart';

const _examples = [
  'Tasks that still need someone this week',
  'What am I working on?',
  'Anything to do with food or meals?',
  'Which issues are overdue?',
  'Who is helping with the winter coat drive?',
  'Ways to help kids in the neighborhood',
];

/// The AI search box, so the "/" keyboard shortcut can put the cursor in it.
final searchFocus = FocusNode();

/// AI search: ask in plain words, by typing or by voice. A spoken question is searched as soon as you stop talking.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with ActionState {
  final _question = TextEditingController();
  SearchResult? _result;
  String _asked = '';
  // Counts searches, so the answer to a cancelled (or replaced) search is ignored when it arrives.
  int _searchId = 0;

  Future<void> _search(String text) async {
    final q = text.trim();
    if (q.isEmpty || busy) return;
    FocusScope.of(context).unfocus();
    final store = Store.read(context);
    final id = ++_searchId;
    setState(() {
      _question.text = q;
      _asked = q;
      _result = null;
      error = null;
      busy = true;
    });
    try {
      final result = await aiSearch(q, members: store.members, issues: store.issues, tasks: store.tasks, me: store.member!);
      if (mounted && id == _searchId) setState(() => _result = result);
    } catch (e) {
      if (mounted && id == _searchId) setState(() => error = api.friendlyError(e));
    } finally {
      if (mounted && id == _searchId) setState(() => busy = false);
    }
  }

  /// Stops waiting for the answer and keeps the question, so it can be fixed and asked again.
  void _cancel() => setState(() {
        _searchId++;
        busy = false;
        error = null;
      });

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    final scheme = Theme.of(context).colorScheme;
    final result = _result;
    return Scaffold(
      appBar: pageBar(context, selfKey: 'search', selfLabel: 'AI search', title: const Text('AI search')),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        const PageHeader(eyebrow: communityName, title: 'Ask anything.', lede: 'Search issues, tasks and people in plain words. Type, or tap the mic and speak.'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: VoiceTextField(
                controller: _question,
                focusNode: searchFocus,
                hint: 'e.g. Unclaimed tasks due this week',
                maxLength: 300,
                micLabel: 'Ask by voice',
                replaceOnSpeech: true,
                textInputAction: TextInputAction.search,
                onSubmitted: _search,
                onSpoken: _search,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: busy
                  ? OutlinedButton(onPressed: _cancel, child: const Text('Cancel'))
                  : FilledButton(
                      onPressed: _question.text.trim().isEmpty ? null : () => _search(_question.text),
                      child: const Text('Search'),
                    ),
            ),
          ]),
        ),
        if (result == null && !busy)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Try asking', style: TextStyle(color: tones.muted)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in _examples) ActionChip(label: Text(e), onPressed: () => _search(e)),
              ]),
            ]),
          ),
        if (busy)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(children: [
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
              const SizedBox(width: 14),
              Expanded(child: Text('Looking through ${store.issues.length} issues and ${store.tasks.length} tasks…', style: TextStyle(color: tones.muted))),
            ]),
          ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ErrorNote(error)),
        if (result != null && !busy) ...[
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: tones.accentTone.bg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Semantics(
              liveRegion: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.auto_awesome, size: 16, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text('AI answer for "$_asked"', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600, fontSize: 14))),
                ]),
                const SizedBox(height: 8),
                Text(result.answer.isNotEmpty ? result.answer : (result.count > 0 ? 'Here is what matched.' : 'Nothing matched that search.'),
                    style: const TextStyle(fontSize: 18, height: 1.45)),
                TextButton(
                  onPressed: () => setState(() {
                    _result = null;
                    _question.clear();
                  }),
                  child: const Text('New search'),
                ),
              ]),
            ),
          ),
          if (result.tasks.isNotEmpty) ...[
            SectionTitle('Tasks', count: result.tasks.length),
            CardColumn(children: [for (final t in result.tasks) TaskCard(task: t, showIssue: true)]),
          ],
          if (result.issues.isNotEmpty) ...[
            SectionTitle('Issues', count: result.issues.length),
            CardColumn(children: [for (final i in result.issues) IssueCard(issue: i)]),
          ],
          if (result.members.isNotEmpty) ...[
            SectionTitle('People', count: result.members.length),
            for (final m in result.members)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Avatar(id: m.id, name: m.name, size: 40),
                title: Text(m.id == store.uid ? '${m.name} (you)' : m.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openMember(context, m.id),
              ),
          ],
        ],
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text('AI answers can be wrong. Open an item to check the details.', style: TextStyle(color: tones.muted, fontSize: 13)),
        ),
      ]),
    );
  }
}
