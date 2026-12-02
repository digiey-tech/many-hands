// Firestore documents as plain Dart objects. Field names match firestore.rules exactly.
import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _date(Object? value) => value is Timestamp ? value.toDate() : null;
String _str(Object? value) => value is String ? value : '';
String? _optStr(Object? value) => value is String && value.isNotEmpty ? value : null;

class Member {
  Member({required this.id, required this.name, required this.email, required this.phone, this.createdAt});
  final String id;
  final String name;
  final String email;
  final String phone;
  /// Kept as the raw Timestamp: a ban stores an exact copy so lifting it can restore the profile.
  final Timestamp? createdAt;

  factory Member.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Member(
      id: doc.id,
      name: _str(d['name']),
      email: _str(d['email']),
      phone: _str(d['phone']),
      createdAt: d['createdAt'] is Timestamp ? d['createdAt'] as Timestamp : null,
    );
  }
}

class Issue {
  Issue({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.ownerId,
    this.dueDate,
    this.createdAt,
  });
  final String id;
  final String title;
  final String description;
  final String status; // open | in_progress | resolved
  final String ownerId;
  final String? dueDate;
  final DateTime? createdAt;

  factory Issue.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Issue(
      id: doc.id,
      title: _str(d['title']),
      description: _str(d['description']),
      status: _str(d['status']).isEmpty ? 'open' : _str(d['status']),
      ownerId: _str(d['ownerId']),
      dueDate: _optStr(d['dueDate']),
      createdAt: _date(d['createdAt']),
    );
  }
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.issueId,
    required this.title,
    required this.description,
    required this.status,
    required this.createdBy,
    this.assigneeId,
    this.dueDate,
    this.createdAt,
  });
  final String id;
  final String issueId;
  final String title;
  final String description;
  final String status; // todo | doing | done
  final String? assigneeId;
  final String createdBy;
  final String? dueDate;
  final DateTime? createdAt;

  factory TaskItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return TaskItem(
      id: doc.id,
      issueId: _str(d['issueId']),
      title: _str(d['title']),
      description: _str(d['description']),
      status: _str(d['status']).isEmpty ? 'todo' : _str(d['status']),
      assigneeId: _optStr(d['assigneeId']),
      createdBy: _str(d['createdBy']),
      dueDate: _optStr(d['dueDate']),
      createdAt: _date(d['createdAt']),
    );
  }
}

/// A task comment ([parentId] is a taskId) or an issue comment ([parentId] is an issueId).
class Comment {
  Comment({required this.id, required this.parentId, required this.authorId, required this.text, this.createdAt});
  final String id;
  final String parentId;
  final String authorId;
  final String text;
  final DateTime? createdAt;

  factory Comment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc, String parentField) {
    final d = doc.data() ?? {};
    return Comment(
      id: doc.id,
      parentId: _str(d[parentField]),
      authorId: _str(d['authorId']),
      text: _str(d['text']),
      createdAt: _date(d['createdAt']),
    );
  }
}

class ChatRoom {
  ChatRoom({required this.id, required this.name, required this.description, this.createdBy, this.createdAt, this.builtIn = false});
  final String id;
  final String name;
  final String description;
  final String? createdBy;
  final DateTime? createdAt;
  final bool builtIn;

  factory ChatRoom.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ChatRoom(
      id: doc.id,
      name: _str(d['name']),
      description: _str(d['description']),
      createdBy: _optStr(d['createdBy']),
      createdAt: _date(d['createdAt']),
    );
  }
}

/// The General room is built in: it has no document, so nobody can rename or delete it.
final generalRoom = ChatRoom(id: 'general', name: 'General', description: 'Anything about the community.', builtIn: true);

class Conversation {
  Conversation({required this.id, required this.participantIds, required this.lastMessage, this.lastSenderId, this.updatedAt});
  final String id;
  final List<String> participantIds;
  final String lastMessage;
  final String? lastSenderId;
  final DateTime? updatedAt;

  factory Conversation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Conversation(
      id: doc.id,
      participantIds: (d['participantIds'] as List? ?? []).whereType<String>().toList(),
      lastMessage: _str(d['lastMessage']),
      lastSenderId: _optStr(d['lastSenderId']),
      updatedAt: _date(d['updatedAt']),
    );
  }
}

class Message {
  Message({required this.id, required this.senderId, required this.text, this.createdAt});
  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  factory Message.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Message(id: doc.id, senderId: _str(d['senderId']), text: _str(d['text']), createdAt: _date(d['createdAt']));
  }
}

class Ban {
  Ban({required this.id, required this.name, required this.email, required this.phone, this.memberCreatedAt, this.createdAt});
  final String id;
  final String name;
  final String email;
  final String phone;
  final Timestamp? memberCreatedAt;
  final DateTime? createdAt;

  factory Ban.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Ban(
      id: doc.id,
      name: _str(d['name']),
      email: _str(d['email']),
      phone: _str(d['phone']),
      memberCreatedAt: d['memberCreatedAt'] is Timestamp ? d['memberCreatedAt'] as Timestamp : null,
      createdAt: _date(d['createdAt']),
    );
  }
}

const taskStatusLabels = {'todo': 'To do', 'doing': 'In progress', 'done': 'Finished'};
const issueStatusLabels = {'open': 'Not started', 'in_progress': 'In progress', 'resolved': 'Resolved'};
