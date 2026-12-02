import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/store.dart';
import 'firebase_options.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screens.dart';
import 'screens/chat_screens.dart';
import 'screens/home_screen.dart';
import 'screens/issue_screens.dart';
import 'screens/member_screens.dart';
import 'screens/search_screen.dart';
import 'screens/shortcuts_screen.dart';
import 'screens/task_screens.dart';
import 'ui/nav.dart'
    show PageFrame, PageInfo, issuesTab, meTab, searchTab, tabLabels;
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(ManyHandsApp(store: AppStore()));
}

/// Light or dark, chosen on the Me tab. Follows the phone until someone picks.
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

class ManyHandsApp extends StatelessWidget {
  const ManyHandsApp({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return Store(
      store: store,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'Many Hands',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          home: const Gate(),
        ),
      ),
    );
  }
}

/// Decides what to show: loading, log in, removed, finish profile, or the app itself.
class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    if (!store.authReady) return const LoadingScreen();
    if (store.user == null) return const AuthScreen();
    if (store.banned == null) return const LoadingScreen();
    if (store.banned!) return const RemovedScreen();
    if (!store.memberReady) return const LoadingScreen();
    if (store.member == null) return const FinishProfileScreen();
    if (!store.dataReady) return const LoadingScreen();
    // Keyed by user, so logging out and in as someone else starts on fresh tabs.
    return Shell(key: ValueKey(store.uid));
  }
}

/// A loading screen that never spins forever: if loading fails, or takes more than 10 seconds,
/// it says what's wrong and offers Try again (and Log out, in case the problem is the account).
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});
  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  Timer? _timer;
  bool _slow = false;

  void _start() {
    _timer?.cancel();
    _slow = false;
    _timer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final error = store.loadError;
    if (error == null && !_slow) return const Scaffold(body: Loading());
    final message = error != null
        ? "The community's information couldn't load. $error"
        : 'This is taking more than 10 seconds to load. Check your internet connection, then try again.';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  error != null ? Icons.cloud_off : Icons.hourglass_bottom,
                  size: 48,
                  color: Tones.of(context).muted,
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, height: 1.45),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    setState(_start);
                    store.retry();
                  },
                  child: const Text('Try again'),
                ),
                if (store.user != null)
                  TextButton(
                    onPressed: store.logOut,
                    child: const Text('Log out'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom tabs. Each tab has its own stack of pages, so the bar stays on screen whatever you open,
/// and the highlighted tab always shows which part of the app you're in. See lib/ui/nav.dart for the rules.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> implements ShellController {
  int _tab = 0;
  final _navigators = List.generate(
    _tabs.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  // True while the app itself clears a tab's pages, so those pages don't send you back to where they came from.
  bool _quiet = false;
  // The pages open in each tab, newest last, so keyboard shortcuts know which issue or task is on screen.
  final _stacks = List.generate(_tabs.length, (_) => <(Widget, PageInfo)>[]);

  static const _tabs = [
    (Icons.home_outlined, Icons.home),
    (Icons.assignment_outlined, Icons.assignment),
    (Icons.auto_awesome_outlined, Icons.auto_awesome),
    (Icons.people_outline, Icons.people),
    (Icons.chat_bubble_outline, Icons.chat_bubble),
    (Icons.person_outline, Icons.person),
    // Admin: only shown to admins.
    (Icons.admin_panel_settings_outlined, Icons.admin_panel_settings),
  ];

  void _clear(int tab) {
    _quiet = true;
    try {
      _navigators[tab].currentState?.popUntil((r) => r.isFirst);
      _stacks[tab].clear();
    } finally {
      _quiet = false;
    }
  }

  /// Tapping the tab you're already on goes back to its first page.
  void _select(int i) => i == _tab ? toRoot(i) : setState(() => _tab = i);

  @override
  void showTab(int tab) => setState(() => _tab = tab);

  @override
  void toRoot(int tab) {
    _clear(tab);
    if (tab != _tab) setState(() => _tab = tab);
  }

  @override
  Future<T?> open<T>(
    Widget page, {
    int? tab,
    String? fromKey,
    String? fromLabel,
  }) {
    final target = tab ?? _tab;
    final crossTab = target != _tab;
    final origin = _tab;
    final info = PageInfo(
      fromKey: fromKey,
      fromLabel: fromLabel,
      originTab: crossTab ? origin : null,
    );
    if (crossTab) {
      // Arriving from another tab starts that tab fresh, so Back leads straight back to where you were.
      _clear(target);
      setState(() => _tab = target);
    }
    final entry = (page, info);
    _stacks[target].add(entry);
    return _navigators[target].currentState!.push<T>(
      MaterialPageRoute(
        builder: (_) => PageFrame(
          info: info,
          child: PopScope(
            // Going back from a page opened in another tab returns to that tab.
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) _stacks[target].remove(entry);
              if (didPop && info.originTab != null && !_quiet && mounted) {
                setState(() => _tab = info.originTab!);
              }
            },
            child: page,
          ),
        ),
      ),
    );
  }

  Widget _rootFor(int i) => PageFrame(
    info: PageInfo(selfKey: 'tab:$i', selfLabel: tabLabels[i]),
    child: switch (i) {
      0 => HomeScreen(onShowIssues: () => _select(1)),
      1 => const IssuesScreen(),
      2 => const SearchScreen(),
      3 => const MembersScreen(),
      4 => const ChatHubScreen(),
      5 => const MeScreen(),
      _ => const AdminScreen(),
    },
  );

  // ---- Keyboard shortcuts (listed on the Shortcuts page, lib/screens/shortcuts_screen.dart) ----

  /// What the current tab shows: the newest page and how it was reached, or the tab's first page.
  (Widget?, String, String) _onScreen() {
    final stack = _stacks[_tab];
    if (stack.isEmpty) return (null, 'tab:$_tab', tabLabels[_tab]);
    final (page, info) = stack.last;
    return (page, info.selfKey, info.selfLabel);
  }

  void _tell(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _newIssue() async {
    final (_, fromKey, fromLabel) = _onScreen();
    final id = await open<String>(
      const IssueFormScreen(),
      tab: issuesTab,
      fromKey: fromKey,
      fromLabel: fromLabel,
    );
    if (id != null && mounted) {
      open(
        IssueDetailScreen(issueId: id),
        tab: issuesTab,
        fromKey: fromKey,
        fromLabel: fromLabel,
      );
    }
  }

  Future<void> _newTask() async {
    final (page, fromKey, fromLabel) = _onScreen();
    final issueId = switch (page) {
      IssueDetailScreen p => p.issueId,
      TaskDetailScreen p => p.issueId,
      _ => null,
    };
    if (issueId == null) {
      _tell(
        'T adds a task to an issue, so open an issue first (press 2 for Issues), then press T.',
      );
      return;
    }
    final id = await open<String>(
      TaskFormScreen(issueId: issueId),
      fromKey: fromKey,
      fromLabel: fromLabel,
    );
    if (id != null && mounted) {
      open(
        TaskDetailScreen(issueId: issueId, taskId: id),
        fromKey: fromKey,
        fromLabel: fromLabel,
      );
    }
  }

  void _edit() {
    final store = Store.read(context);
    final (page, fromKey, fromLabel) = _onScreen();
    switch (page) {
      case IssueDetailScreen p:
        open(
          IssueFormScreen(issueId: p.issueId),
          fromKey: fromKey,
          fromLabel: fromLabel,
        );
      case TaskDetailScreen p:
        final task = store.taskById(p.taskId);
        final ownerId = store.issueById(p.issueId)?.ownerId;
        if (task != null &&
            (task.createdBy == store.uid || ownerId == store.uid)) {
          open(
            TaskFormScreen(issueId: p.issueId, taskId: p.taskId),
            fromKey: fromKey,
            fromLabel: fromLabel,
          );
        } else {
          _tell(
            task == null
                ? "You can't edit this task because it was deleted. Go back to the issue."
                : task.createdBy == ownerId
                ? "You can't edit this task. Only ${store.nameOf(ownerId)}, who created it and owns the issue, can."
                : "You can't edit this task. Only ${store.nameOf(task.createdBy)} (who created it) or ${store.nameOf(ownerId)} (the issue's owner) can.",
          );
        }
      default:
        _tell(
          'E edits the issue or task on screen, so open one first, then press E.',
        );
    }
  }

  // Listens app-wide rather than through a Focus widget: switching tabs can leave keyboard focus outside any
  // one widget, and the shortcuts must still work then.
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    super.dispose();
  }

  bool _onHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    // A pop-up (like a confirm dialog) is open: leave the keys to it.
    if (Navigator.of(context, rootNavigator: true).canPop()) return false;
    final count = Store.read(context).isAdmin ? _tabs.length : _tabs.length - 1;
    return _onKey(event, count) == KeyEventResult.handled;
  }

  KeyEventResult _onKey(KeyEvent event, int count) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    // Never while typing in a box.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        (focused.widget is EditableText ||
            focused.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _navigators[_tab].currentState?.maybePop();
      return KeyEventResult.handled;
    }
    final char = event.character?.toLowerCase();
    final digit = int.tryParse(char ?? '');
    if (digit != null && digit >= 1 && digit <= count) {
      _select(digit - 1);
      return KeyEventResult.handled;
    }
    switch (char) {
      case '/':
        showTab(searchTab);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => searchFocus.requestFocus(),
        );
      case 'n':
        _newIssue();
      case 't':
        _newTask();
      case 'e':
        _edit();
      case '?':
        final (_, fromKey, fromLabel) = _onScreen();
        open(
          const ShortcutsScreen(),
          tab: meTab,
          fromKey: fromKey,
          fromLabel: fromLabel,
        );
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // The Admin tab is only there for admins. If someone stops being one while on it, go Home.
    final count = Store.of(context).isAdmin ? _tabs.length : _tabs.length - 1;
    if (_tab >= count) _tab = 0;
    return ShellScope(
      controller: this,
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < count; i++)
              // Only the visible tab answers the phone's back button: it does the same as the Back button on screen.
              NavigatorPopHandler(
                enabled: i == _tab,
                onPopWithResult: (_) => _navigators[i].currentState?.maybePop(),
                child: Navigator(
                  key: _navigators[i],
                  onGenerateRoute: (_) =>
                      MaterialPageRoute(builder: (_) => _rootFor(i)),
                ),
              ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _select,
          destinations: [
            for (var i = 0; i < count; i++)
              NavigationDestination(
                icon: Icon(_tabs[i].$1),
                selectedIcon: Icon(_tabs[i].$2),
                label: tabLabels[i],
              ),
          ],
        ),
      ),
    );
  }
}

abstract class ShellController {
  void showTab(int tab);
  void toRoot(int tab);
  Future<T?> open<T>(
    Widget page, {
    int? tab,
    String? fromKey,
    String? fromLabel,
  });
}

/// Lets any page switch tabs or open a page in the tab it belongs to.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.controller, required super.child});
  final ShellController controller;

  static ShellController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>()?.controller;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
