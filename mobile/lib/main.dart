import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/store.dart';
import 'firebase_options.dart';
import 'screens/auth_screens.dart';
import 'screens/chat_screens.dart';
import 'screens/home_screen.dart';
import 'screens/issue_screens.dart';
import 'screens/member_screens.dart';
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
    if (!store.authReady) return const Scaffold(body: Loading());
    if (store.user == null) return const AuthScreen();
    if (store.banned == null) return const Scaffold(body: Loading());
    if (store.banned!) return const RemovedScreen();
    if (!store.memberReady) return const Scaffold(body: Loading());
    if (store.member == null) return const FinishProfileScreen();
    if (!store.dataReady) return const Scaffold(body: Loading());
    // Keyed by user, so logging out and in as someone else starts on fresh tabs.
    return Shell(key: ValueKey(store.uid));
  }
}

/// The bottom tabs. Each tab has its own stack of pages, so the bar stays on screen whatever you open,
/// and the highlighted tab always shows which part of the app you're in.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  final _navigators = List.generate(_tabs.length, (_) => GlobalKey<NavigatorState>());

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.assignment_outlined, Icons.assignment, 'Issues'),
    (Icons.people_outline, Icons.people, 'Members'),
    (Icons.chat_bubble_outline, Icons.chat_bubble, 'Chat'),
    (Icons.person_outline, Icons.person, 'Me'),
  ];

  /// Tapping the tab you're already on goes back to its first page.
  void _select(int i) {
    if (i == _tab) {
      _navigators[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _tab = i);
    }
  }

  Widget _rootFor(int i) => switch (i) {
        0 => HomeScreen(onShowIssues: () => _select(1)),
        1 => const IssuesScreen(),
        2 => const MembersScreen(),
        3 => const ChatHubScreen(),
        _ => const MeScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return ShellScope(
      showTab: _select,
      child: Scaffold(
        body: IndexedStack(index: _tab, children: [
          for (var i = 0; i < _tabs.length; i++)
            // Only the visible tab answers the back button: it steps back within that tab.
            NavigatorPopHandler(
              enabled: i == _tab,
              onPopWithResult: (_) => _navigators[i].currentState?.maybePop(),
              child: Navigator(
                key: _navigators[i],
                onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => _rootFor(i)),
              ),
            ),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _select,
          destinations: [for (final t in _tabs) NavigationDestination(icon: Icon(t.$1), selectedIcon: Icon(t.$2), label: t.$3)],
        ),
      ),
    );
  }
}

/// Lets any page switch tabs, e.g. opening your own profile goes to the Me tab.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.showTab, required super.child});
  final void Function(int tab) showTab;

  static ShellScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
