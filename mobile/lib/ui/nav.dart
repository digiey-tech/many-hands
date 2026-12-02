// Moving between screens.
//
// Rules (so people always know where they are and how to get back):
//  - Each kind of page lives in its own tab (issues and tasks in Issues, profiles in Members, chats in Chat),
//    so the highlighted tab always matches what's on screen.
//  - Every page has a labelled "Back (where you came from)" button that returns to the previous screen,
//    even if that was in another tab.
//  - When the previous screen isn't the page's parent (say, a task opened from Home instead of from its
//    issue), a second labelled button goes up to the parent.
import 'package:flutter/material.dart';

import '../data/store.dart';
import '../main.dart' show ShellScope;
import '../screens/admin_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/chat_screens.dart';
import '../screens/issue_screens.dart';
import '../screens/member_screens.dart';
import '../screens/search_screen.dart';
import '../screens/shortcuts_screen.dart';
import '../screens/task_screens.dart';

// Tabs, in bottom-bar order.
const homeTab = 0, issuesTab = 1, searchTab = 2, membersTab = 3, chatTab = 4, meTab = 5, adminTab = 6;
const tabLabels = ['Home', 'Issues', 'AI search', 'Members', 'Chat', 'Me', 'Admin'];

/// What a page knows about how it was reached. [selfKey]/[selfLabel] are filled in by the page's own
/// [pageBar], so pages opened from it know what to call it in their Back button.
class PageInfo {
  PageInfo({this.fromKey, this.fromLabel, this.originTab, this.selfKey = '', this.selfLabel = ''});
  final String? fromKey;
  final String? fromLabel;
  /// Set when the page was opened from another tab: going back returns to that tab.
  final int? originTab;
  String selfKey;
  String selfLabel;
}

class PageFrame extends InheritedWidget {
  const PageFrame({super.key, required this.info, required super.child});
  final PageInfo info;

  static PageInfo? of(BuildContext context) => context.getInheritedWidgetOfExactType<PageFrame>()?.info;

  @override
  bool updateShouldNotify(PageFrame oldWidget) => false;
}

/// The parent of a page in the app's hierarchy, for the "up" button.
class UpLink {
  const UpLink({required this.key, required this.label, required this.go});
  final String key;
  final String label;
  final void Function(BuildContext context) go;
}

UpLink tabRootLink(int tab, String label) =>
    UpLink(key: 'tab:$tab', label: label, go: (context) => ShellScope.maybeOf(context)?.toRoot(tab));

/// The top bar for every page that isn't a tab's first page: title, actions, and the labelled
/// Back button (plus an Up button when the previous screen isn't this page's parent).
PreferredSizeWidget pageBar(
  BuildContext context, {
  required String selfKey,
  required String selfLabel,
  Widget? title,
  List<Widget>? actions,
  UpLink? up,
}) {
  final info = PageFrame.of(context);
  // A tab's first page (AI search is one) has nowhere to go back to, so it gets a plain title bar.
  if (!Navigator.of(context).canPop()) return AppBar(title: title, actions: actions);
  if (info != null) {
    info.selfKey = selfKey;
    info.selfLabel = selfLabel;
  }
  final backTo = info?.fromLabel;
  final showUp = up != null && up.key != info?.fromKey;
  Widget navButton({required IconData icon, required String label, required String tooltip, required VoidCallback onPressed}) =>
      Flexible(
        child: Tooltip(
          message: tooltip,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
            icon: Icon(icon, size: 20),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: onPressed,
          ),
        ),
      );
  return AppBar(
    automaticallyImplyLeading: false,
    title: title,
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(44),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
        child: Row(children: [
          navButton(
            icon: Icons.arrow_back,
            label: backTo == null ? 'Back' : 'Back ($backTo)',
            tooltip: backTo == null ? 'Go back' : 'Go back to $backTo',
            onPressed: () => Navigator.maybePop(context),
          ),
          if (showUp) ...[
            const SizedBox(width: 4),
            navButton(icon: Icons.arrow_upward, label: up.label, tooltip: 'Go up to ${up.label}', onPressed: () => up.go(context)),
          ],
        ]),
      ),
    ),
  );
}

/// Opens [page] in [tab] (null: the tab you're in), remembering where you came from.
Future<T?> _open<T>(BuildContext context, Widget page, {int? tab}) {
  final from = PageFrame.of(context);
  final shell = ShellScope.maybeOf(context);
  if (shell == null) {
    return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));
  }
  return shell.open<T>(page, tab: tab, fromKey: from?.selfKey, fromLabel: from?.selfLabel);
}

void openIssue(BuildContext context, String issueId) => _open(context, IssueDetailScreen(issueId: issueId), tab: issuesTab);

void openTask(BuildContext context, String issueId, String taskId) =>
    _open(context, TaskDetailScreen(issueId: issueId, taskId: taskId), tab: issuesTab);

/// Your own profile is the Me tab; anyone else's opens in Members.
void openMember(BuildContext context, String memberId) {
  if (memberId == Store.read(context).uid) {
    final shell = ShellScope.maybeOf(context);
    shell != null ? shell.showTab(meTab) : _open(context, const MeScreen(standalone: true));
  } else {
    _open(context, MemberProfileScreen(memberId: memberId), tab: membersTab);
  }
}

void openConversation(BuildContext context, String conversationId) =>
    _open(context, ConversationScreen(conversationId: conversationId), tab: chatTab);

void openRoom(BuildContext context, String roomId) => _open(context, ChatRoomScreen(roomId: roomId), tab: chatTab);

// Tools and forms open in the tab you're in.
Future<String?> openIssueForm(BuildContext context, {String? issueId}) => _open<String>(context, IssueFormScreen(issueId: issueId));

Future<String?> openTaskForm(BuildContext context, {required String issueId, String? taskId}) =>
    _open<String>(context, TaskFormScreen(issueId: issueId, taskId: taskId));

/// AI search is a tab of its own, so the search and its results stay put while you look at them.
void openSearch(BuildContext context) {
  final shell = ShellScope.maybeOf(context);
  shell != null ? shell.showTab(searchTab) : _open(context, const SearchScreen());
}

void openCalendar(BuildContext context) => _open(context, const CalendarScreen());

/// Admin is a tab of its own (shown only to admins).
void openAdmin(BuildContext context) {
  final shell = ShellScope.maybeOf(context);
  shell != null ? shell.showTab(adminTab) : _open(context, const AdminScreen());
}

void openShortcuts(BuildContext context) => _open(context, const ShortcutsScreen(), tab: meTab);

void openEditProfile(BuildContext context) => _open(context, const EditProfileScreen(), tab: meTab);
