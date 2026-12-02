import 'package:flutter/material.dart';

import '../data/store.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Shortcuts for a hardware keyboard (a tablet or a phone with a Bluetooth keyboard). They only work when
/// you aren't typing in a box, and never with Ctrl, Cmd or Alt held. Handled in main.dart (Shell).
const actionShortcuts = [
  (['/'], 'Open AI search, ready to type'),
  (['N'], 'Start a new issue'),
  (['T'], "Add a task to the issue you're looking at"),
  (['E'], "Edit the issue or task you're looking at (if you're allowed to)"),
  (['?'], 'Show this list of shortcuts'),
  (['Esc'], 'Go back, or close a form'),
];

class ShortcutsScreen extends StatelessWidget {
  const ShortcutsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tabCount = store.isAdmin ? tabLabels.length : tabLabels.length - 1;
    final pages = [for (var i = 0; i < tabCount; i++) (['${i + 1}'], 'Go to ${tabLabels[i]}')];
    return Scaffold(
      appBar: pageBar(context, selfKey: 'shortcuts', selfLabel: 'Keyboard shortcuts', title: const Text('Keyboard shortcuts'), up: tabRootLink(meTab, 'Me')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        const PageHeader(
          title: 'Keyboard shortcuts.',
          lede: "With a keyboard connected (a tablet, or a phone with a Bluetooth keyboard), press a key to jump straight there. Shortcuts work whenever you're not typing in a box.",
        ),
        const SectionTitle('Actions.'),
        _ShortcutList(rows: actionShortcuts),
        const SectionTitle('Pages.', subtitle: 'The numbers follow the order of the tabs at the bottom.'),
        _ShortcutList(rows: pages),
      ]),
    );
  }
}

class _ShortcutList extends StatelessWidget {
  const _ShortcutList({required this.rows});
  final List<(List<String>, String)> rows;

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(color: tones.card, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: tones.muted.withValues(alpha: 0.2)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              SizedBox(
                width: 64,
                child: Wrap(spacing: 4, children: [
                  for (final k in rows[i].$1)
                    Container(
                      constraints: const BoxConstraints(minWidth: 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          top: BorderSide(color: tones.muted.withValues(alpha: 0.4)),
                          left: BorderSide(color: tones.muted.withValues(alpha: 0.4)),
                          right: BorderSide(color: tones.muted.withValues(alpha: 0.4)),
                          bottom: BorderSide(color: tones.muted.withValues(alpha: 0.4), width: 3),
                        ),
                      ),
                      child: Text(k, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(rows[i].$2, style: const TextStyle(fontSize: 16, height: 1.35))),
            ]),
          ),
        ],
      ]),
    );
  }
}
