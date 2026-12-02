// Every write the app makes. Shapes match firestore.rules exactly (the same rules the website uses),
// so the server enforces ownership: the app's buttons only hide what the rules would refuse anyway.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';

final _db = FirebaseFirestore.instance;
FieldValue get _now => FieldValue.serverTimestamp();

const maxMessageLength = 2000;
const maxRoomNameLength = 60;
const maxRoomDescriptionLength = 280;

/// An error with a message that's fine to show people.
class AppError implements Exception {
  AppError(this.message);
  final String message;
  @override
  String toString() => message;
}

// Every message says what went wrong and what to do about it.
const _checkConnection = "Couldn't reach the server. Check your internet connection, then try again.";
const _wrongLogin = 'The email or password is wrong. Check both for typos, or tap "Forgot your password?" to reset it.';
const _logInAgain = 'Your login has expired. Log out, then log back in.';

const _messages = {
  // Logging in and signing up
  'email-already-in-use': 'That email already has an account. Log in instead, or sign up with a different email.',
  'invalid-email': 'That email address isn\'t valid. Check it for typos, like a missing "@" or an extra space.',
  'missing-email': 'The email is empty. Enter your email, then try again.',
  'missing-password': 'The password is empty. Enter your password, then try again.',
  'weak-password': 'That password is too weak. Use at least 8 characters.',
  'wrong-password': _wrongLogin,
  'invalid-credential': _wrongLogin,
  'invalid-login-credentials': _wrongLogin,
  'user-not-found': _wrongLogin,
  'user-disabled': 'This account has been switched off in Firebase. Ask an organizer to turn it back on.',
  'too-many-requests': 'Too many attempts from this device, so Firebase paused them. Wait a few minutes, then try again.',
  'network-request-failed': _checkConnection,
  'user-token-expired': _logInAgain,
  'requires-recent-login': 'This change needs a recent login. Enter your password (or log out and back in), then try again.',
  'operation-not-allowed': 'Email and password login is turned off for this app. An organizer needs to turn it on in the Firebase console (Authentication › Sign-in method).',
  // Reading and saving data
  'permission-denied': "You're not allowed to make this change. Who can edit it may have changed (for example, someone else took the task). Go back and reopen the page to see the latest, and ask the owner if it needs changing.",
  'unauthenticated': _logInAgain,
  'unavailable': _checkConnection,
  'deadline-exceeded': 'The server took too long to answer. Check your internet connection, then try again.',
  'not-found': "This was deleted by someone else. Go back to see what's still there.",
  'aborted': 'Someone else changed this at the same moment. Try again.',
  'already-exists': 'This already exists. Go back and reopen the page to see it.',
  'resource-exhausted': 'The app has hit its Firebase usage limit for now. Wait a few minutes and try again. If it keeps happening, tell an organizer.',
  'failed-precondition': "The server couldn't do this right now. Go back, reopen the page, then try again.",
  'invalid-argument': "Something you entered isn't allowed (for example, an empty title or a text that's too long). Check each field, then try again.",
  'cancelled': 'This was cancelled before it finished. Try again.',
};

String _unexpected(String? code) =>
    'Something unexpected went wrong${code != null ? ' (error code: $code)' : ''}. Try again. If it keeps happening, '
    'close and reopen the app and tell an organizer ${code != null ? 'that code' : 'what you were doing'}.';

String friendlyError(Object error) {
  if (error is AppError) return error.message;
  if (error is FirebaseException) return _messages[error.code] ?? _unexpected(error.code);
  if (error is TimeoutException) {
    return "The server didn't respond within 20 seconds. Check your internet connection, then try again.";
  }
  return _unexpected(null);
}

/// Firestore queues writes while offline and their futures never finish, which would leave buttons
/// spinning. Give up after a while instead, so two people can't both "take" a task unknowingly.
Future<T> _send<T>(Future<T> write) => write.timeout(const Duration(seconds: 20));

// ---- Members ----

Future<void> saveNewMember(String uid, {required String name, required String email, required String phone}) =>
    _send(_db.doc('members/$uid').set({'name': name, 'email': email, 'phone': phone, 'createdAt': _now}));

Future<void> updateMember(String uid, Map<String, Object?> patch) => _send(_db.doc('members/$uid').update(patch));

// ---- Issues ----

Future<String> createIssue(String uid, {required String title, required String description, required String status, String? dueDate}) async {
  final ref = _db.collection('issues').doc();
  await _send(ref.set({
    'title': title,
    'description': description,
    'status': status,
    'dueDate': dueDate,
    'ownerId': uid,
    'createdAt': _now,
  }));
  return ref.id;
}

Future<void> updateIssue(String id, Map<String, Object?> patch) => _send(_db.doc('issues/$id').update(patch));

/// Deletes an issue and every task on it in one go. Owners and admins may do this.
Future<void> deleteIssueWithTasks(String issueId, List<String> taskIds) {
  final batch = _db.batch();
  for (final id in taskIds) {
    batch.delete(_db.doc('tasks/$id'));
  }
  batch.delete(_db.doc('issues/$issueId'));
  return _send(batch.commit());
}

// ---- Tasks ----

Future<String> createTask(String uid, {
  required String issueId,
  required String title,
  required String description,
  required String status,
  String? assigneeId,
  String? dueDate,
}) async {
  final ref = _db.collection('tasks').doc();
  await _send(ref.set({
    'issueId': issueId,
    'title': title,
    'description': description,
    'status': status,
    'assigneeId': assigneeId,
    'dueDate': dueDate,
    'createdBy': uid,
    'createdAt': _now,
  }));
  return ref.id;
}

Future<void> updateTask(String id, Map<String, Object?> patch) => _send(_db.doc('tasks/$id').update(patch));

Future<void> takeTask(String id, String uid) async {
  try {
    await _send(_db.doc('tasks/$id').update({'assigneeId': uid}));
  } on FirebaseException catch (e) {
    // The rules only refuse this when someone else claimed it first.
    if (e.code == 'permission-denied') throw AppError('Someone else took this task a moment before you. Pick another task that still needs someone.');
    rethrow;
  }
}

Future<void> deleteTask(String id) => _send(_db.doc('tasks/$id').delete());

// ---- Comments: task comments live in 'comments', issue comments in 'issueComments' ----

Future<void> addComment(String collection, String parentField, String uid, String parentId, String text) =>
    _send(_db.collection(collection).doc().set({parentField: parentId, 'authorId': uid, 'text': text, 'createdAt': _now}));

Future<void> updateComment(String collection, String id, String text) => _send(_db.doc('$collection/$id').update({'text': text}));

Future<void> deleteComment(String collection, String id) => _send(_db.doc('$collection/$id').delete());

// ---- Admin ----

/// Records the ban, deletes the profile, and frees the tasks they held, all at once.
Future<void> kickMember(String adminUid, Member member, List<String> heldTaskIds) {
  final batch = _db.batch();
  batch.set(_db.doc('bans/${member.id}'), {
    'name': member.name,
    'email': member.email,
    'phone': member.phone,
    'memberCreatedAt': member.createdAt,
    'bannedBy': adminUid,
    'createdAt': _now,
  });
  for (final id in heldTaskIds) {
    batch.update(_db.doc('tasks/$id'), {'assigneeId': null});
  }
  batch.delete(_db.doc('members/${member.id}'));
  return _send(batch.commit());
}

/// Lets a removed person back in and puts their profile back exactly as it was.
Future<void> unbanMember(Ban ban) {
  final batch = _db.batch();
  batch.delete(_db.doc('bans/${ban.id}'));
  if (ban.phone.isNotEmpty) {
    batch.set(_db.doc('members/${ban.id}'), {
      'name': ban.name,
      'email': ban.email,
      'phone': ban.phone,
      'createdAt': ban.memberCreatedAt,
    });
  }
  return _send(batch.commit());
}

// ---- Direct messages ----

String conversationIdFor(String a, String b) {
  if (a.isEmpty || b.isEmpty || a == b) throw AppError("You can't start a conversation with yourself. Open someone else's profile and tap Message.");
  final ids = [a, b]..sort();
  return ids.map((id) => Uri.encodeComponent(id).replaceAll('~', '%7E')).join('~');
}

Future<String> openConversation(String uid, String otherUid) async {
  final id = conversationIdFor(uid, otherUid);
  final participantIds = [uid, otherUid]..sort();
  final ref = _db.doc('conversations/$id');
  await _send(_db.runTransaction((tx) async {
    final snap = await tx.get(ref);
    if (snap.exists) return;
    tx.set(ref, {
      'participantIds': participantIds,
      'createdAt': _now,
      'updatedAt': _now,
      'lastMessage': '',
      'lastMessageId': null,
      'lastSenderId': null,
    });
  }));
  return id;
}

Future<void> sendDirectMessage(String conversationId, String senderId, String value) async {
  final text = value.trim();
  if (text.isEmpty || text.length > maxMessageLength) throw AppError('Messages must be 1 to 2,000 characters. Add some text or shorten it, then send again.');
  final convRef = _db.doc('conversations/$conversationId');
  final msgRef = convRef.collection('messages').doc();
  await _send(_db.runTransaction((tx) async {
    final snap = await tx.get(convRef);
    final ids = (snap.data()?['participantIds'] as List?) ?? const [];
    if (!snap.exists || !ids.contains(senderId)) throw AppError("You're not part of this conversation, so you can't send messages in it. Open Chat › Messages to see your own conversations.");
    tx.set(msgRef, {'senderId': senderId, 'text': text, 'createdAt': _now});
    tx.update(convRef, {'updatedAt': _now, 'lastMessage': text, 'lastMessageId': msgRef.id, 'lastSenderId': senderId});
  }));
}

// ---- Public chat rooms ----

Future<String> createRoom(String uid, String name, String description) async {
  final ref = _db.collection('chatRooms').doc();
  await _send(ref.set({'name': name.trim(), 'description': description.trim(), 'createdBy': uid, 'createdAt': _now}));
  return ref.id;
}

Future<void> deleteRoom(String roomId) => _send(_db.doc('chatRooms/$roomId').delete());

Future<void> sendRoomMessage(String roomId, String senderId, String value) {
  final text = value.trim();
  if (text.isEmpty || text.length > maxMessageLength) throw AppError('Messages must be 1 to 2,000 characters. Add some text or shorten it, then send again.');
  return _send(_db.collection('chatRooms/$roomId/messages').doc().set({'senderId': senderId, 'text': text, 'createdAt': _now}));
}

Future<void> deleteRoomMessage(String roomId, String messageId) => _send(_db.doc('chatRooms/$roomId/messages/$messageId').delete());

// ---- Live reads used by single screens ----

Stream<List<Comment>> commentsFor(String collection, String parentField, String parentId) => _db
    .collection(collection)
    .where(parentField, isEqualTo: parentId)
    .snapshots()
    .map((s) => s.docs.map((d) => Comment.fromDoc(d, parentField)).toList()
      ..sort((a, b) => (a.createdAt ?? DateTime.now()).compareTo(b.createdAt ?? DateTime.now())));

Stream<List<ChatRoom>> roomsStream() => _db.collection('chatRooms').snapshots().map((s) =>
    s.docs.map(ChatRoom.fromDoc).toList()..sort((a, b) => (a.createdAt ?? DateTime.now()).compareTo(b.createdAt ?? DateTime.now())));

Stream<ChatRoom?> roomStream(String roomId) => roomId == generalRoom.id
    ? Stream.value(generalRoom)
    : _db.doc('chatRooms/$roomId').snapshots().map((s) => s.exists ? ChatRoom.fromDoc(s) : null);

Stream<List<Message>> roomMessages(String roomId) =>
    _db.collection('chatRooms/$roomId/messages').orderBy('createdAt').snapshots().map((s) => s.docs.map(Message.fromDoc).toList());

Stream<List<Conversation>> conversationsFor(String uid) => _db
    .collection('conversations')
    .where('participantIds', arrayContains: uid)
    .snapshots()
    .map((s) => s.docs.map(Conversation.fromDoc).toList()
      ..sort((a, b) => (b.updatedAt ?? DateTime.now()).compareTo(a.updatedAt ?? DateTime.now())));

Stream<List<Message>> conversationMessages(String id) =>
    _db.collection('conversations/$id/messages').orderBy('createdAt').snapshots().map((s) => s.docs.map(Message.fromDoc).toList());

Stream<List<Ban>> bansStream() => _db.collection('bans').snapshots().map((s) => s.docs.map(Ban.fromDoc).toList());

Stream<Set<String>> adminIdsStream() => _db.collection('admins').snapshots().map((s) => s.docs.map((d) => d.id).toSet());

// ---- Account ----

Future<void> signUp({required String name, required String phone, required String email, required String password}) async {
  final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
  await saveNewMember(cred.user!.uid, name: name, phone: phone, email: cred.user!.email ?? email);
}
