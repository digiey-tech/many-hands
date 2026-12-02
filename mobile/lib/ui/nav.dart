// One place for moving between screens.
import 'package:flutter/material.dart';

import '../data/store.dart';
import '../main.dart' show ShellScope;
import '../screens/calendar_screen.dart';
import '../screens/chat_screens.dart';
import '../screens/issue_screens.dart';
import '../screens/member_screens.dart';
import '../screens/search_screen.dart';
import '../screens/task_screens.dart';
import '../screens/admin_screen.dart';

Future<T?> _push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

void openIssue(BuildContext context, String issueId) => _push(context, IssueDetailScreen(issueId: issueId));

void openTask(BuildContext context, String issueId, String taskId) =>
    _push(context, TaskDetailScreen(issueId: issueId, taskId: taskId));

/// Your own profile is the Me tab; anyone else gets their profile page.
void openMember(BuildContext context, String memberId) {
  if (memberId == Store.read(context).uid) {
    final shell = ShellScope.maybeOf(context);
    shell != null ? shell.showTab(4) : _push(context, const MeScreen(standalone: true));
  } else {
    _push(context, MemberProfileScreen(memberId: memberId));
  }
}

Future<String?> openIssueForm(BuildContext context, {String? issueId}) => _push<String>(context, IssueFormScreen(issueId: issueId));

Future<String?> openTaskForm(BuildContext context, {required String issueId, String? taskId}) =>
    _push<String>(context, TaskFormScreen(issueId: issueId, taskId: taskId));

void openSearch(BuildContext context) => _push(context, const SearchScreen());

void openCalendar(BuildContext context) => _push(context, const CalendarScreen());

void openConversation(BuildContext context, String conversationId) =>
    _push(context, ConversationScreen(conversationId: conversationId));

void openRoom(BuildContext context, String roomId) => _push(context, ChatRoomScreen(roomId: roomId));

void openAdmin(BuildContext context) => _push(context, const AdminScreen());

void openEditProfile(BuildContext context) => _push(context, const EditProfileScreen());
