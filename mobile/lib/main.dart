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

/// The bottom tabs. Each tab keeps its own screen state while you switch.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.assignment_outlined, Icons.assignment, 'Issues'),
    (Icons.people_outline, Icons.people, 'Members'),
    (Icons.chat_bubble_outline, Icons.chat_bubble, 'Chat'),
    (Icons.person_outline, Icons.person, 'Me'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        HomeScreen(onShowIssues: () => setState(() => _tab = 1)),
        const IssuesScreen(),
        const MembersScreen(),
        const ChatHubScreen(),
        const MeScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [for (final t in _tabs) NavigationDestination(icon: Icon(t.$1), selectedIcon: Icon(t.$2), label: t.$3)],
      ),
    );
  }
}
