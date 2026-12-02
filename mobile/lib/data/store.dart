// The app's shared state: who is signed in, their profile, and live copies of the three shared
// collections. A community is small, so live listeners keep every screen simple and current.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../logic/dates.dart';
import '../models.dart';
import 'api.dart' as api;

class AppStore extends ChangeNotifier {
  AppStore() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onUser);
  }

  final _db = FirebaseFirestore.instance;
  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription> _userSubs = [];
  final List<StreamSubscription> _dataSubs = [];
  StreamSubscription? _memberSub;

  bool authReady = false;
  User? user;
  bool? banned; // null while loading
  bool isAdmin = false;
  bool memberReady = false;
  Member? member;
  bool signingUp = false;
  /// Why the profile or the shared lists couldn't load, if they couldn't. Shown with a Try again button.
  String? loadError;

  List<Member> members = [];
  List<Issue> issues = [];
  List<TaskItem> tasks = [];
  bool _membersReady = false, _issuesReady = false, _tasksReady = false;
  bool get dataReady => _membersReady && _issuesReady && _tasksReady;

  String get uid => user!.uid;

  void _cancel(List<StreamSubscription> subs) {
    for (final s in subs) {
      s.cancel();
    }
    subs.clear();
  }

  void _onUser(User? next) {
    _cancel(_userSubs);
    _cancel(_dataSubs);
    _memberSub?.cancel();
    _memberSub = null;
    user = next;
    authReady = true;
    banned = null;
    isAdmin = false;
    member = null;
    memberReady = false;
    loadError = null;
    members = [];
    issues = [];
    tasks = [];
    _membersReady = _issuesReady = _tasksReady = false;
    notifyListeners();
    if (next == null) return;

    _userSubs.add(_db.doc('bans/${next.uid}').snapshots().listen((s) {
      final wasBanned = banned;
      banned = s.exists;
      if (wasBanned != banned) banned! ? _stopMemberData() : _startMemberData();
      notifyListeners();
    }, onError: (_) {
      banned = false;
      _startMemberData();
      notifyListeners();
    }));
    _userSubs.add(_db.doc('admins/${next.uid}').snapshots().listen((s) {
      isAdmin = s.exists;
      notifyListeners();
    }, onError: (_) {
      isAdmin = false;
      notifyListeners();
    }));
  }

  void _stopMemberData() {
    _memberSub?.cancel();
    _memberSub = null;
    _cancel(_dataSubs);
    member = null;
    memberReady = false;
  }

  // Only once we know the user isn't removed: the rules refuse a removed person's reads.
  void _startMemberData() {
    _stopMemberData();
    final current = user;
    if (current == null) return;
    _memberSub = _db.doc('members/${current.uid}').snapshots().listen((snap) {
      // A missing doc in the cache proves nothing, so wait for the server's answer.
      if (!snap.exists && (snap.metadata.isFromCache || signingUp)) return;
      member = snap.exists ? Member.fromDoc(snap) : null;
      memberReady = true;
      // After a verified email change, the login email is newer than the profile. Catch up here.
      final loginEmail = current.email;
      if (member != null && loginEmail != null && member!.email != loginEmail) {
        api.updateMember(current.uid, {'email': loginEmail}).catchError((_) {});
      }
      if (member != null && _dataSubs.isEmpty) _startSharedData();
      notifyListeners();
    }, onError: _failed);
  }

  void _failed(Object error) {
    loadError = api.friendlyError(error);
    notifyListeners();
  }

  /// Starts loading again from scratch, after a failure or a very slow start.
  void retry() => _onUser(FirebaseAuth.instance.currentUser);

  int _created(DateTime? d) => d?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch;

  void _startSharedData() {
    _dataSubs.add(_db.collection('members').snapshots().listen((s) {
      members = s.docs.map(Member.fromDoc).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _membersReady = true;
      notifyListeners();
    }, onError: _failed));
    _dataSubs.add(_db.collection('issues').snapshots().listen((s) {
      // Newest issues first, like the website.
      issues = s.docs.map(Issue.fromDoc).toList()..sort((a, b) => _created(b.createdAt).compareTo(_created(a.createdAt)));
      _issuesReady = true;
      notifyListeners();
    }, onError: _failed));
    _dataSubs.add(_db.collection('tasks').snapshots().listen((s) {
      tasks = s.docs.map(TaskItem.fromDoc).toList()..sort((a, b) => _created(a.createdAt).compareTo(_created(b.createdAt)));
      _tasksReady = true;
      notifyListeners();
    }, onError: _failed));
  }

  // ---- Lookups ----

  Member? memberById(String? id) {
    if (id == null) return null;
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Issue? issueById(String? id) {
    for (final i in issues) {
      if (i.id == id) return i;
    }
    return null;
  }

  TaskItem? taskById(String? id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  String nameOf(String? id) => memberById(id)?.name ?? 'A former member';

  /// "you" for the signed-in member, otherwise their name.
  String who(String? id) => id == user?.uid ? 'you' : nameOf(id);

  List<TaskItem> tasksFor(String issueId) => tasks.where((t) => t.issueId == issueId).toList();

  /// Member Workload Indicator: tasks a member holds across all issues, not counting finished ones.
  int activeTaskCount(String id) => tasks.where((t) => t.assigneeId == id && t.status != 'done').length;

  /// Tasks whose issue still exists, so they can be opened.
  List<TaskItem> get openableTasks {
    final ids = issues.map((i) => i.id).toSet();
    return tasks.where((t) => ids.contains(t.issueId)).toList();
  }

  List<TaskItem> myUnfinishedTasks() =>
      sortBySoonestDue(openableTasks.where((t) => t.assigneeId == user?.uid && t.status != 'done'), (t) => t.dueDate);

  // ---- Account ----

  Future<void> signUp({required String name, required String phone, required String email, required String password}) async {
    signingUp = true;
    try {
      await api.signUp(name: name, phone: phone, email: email, password: password);
    } finally {
      signingUp = false;
    }
  }

  Future<void> logOut() => FirebaseAuth.instance.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _cancel(_userSubs);
    _stopMemberData();
    super.dispose();
  }
}

/// Makes the store available to every screen: `Store.of(context)` (rebuilds on change).
class Store extends InheritedNotifier<AppStore> {
  const Store({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Store>()!.notifier!;

  /// For callbacks: reads the store without subscribing to changes.
  static AppStore read(BuildContext context) => context.getInheritedWidgetOfExactType<Store>()!.notifier!;
}
