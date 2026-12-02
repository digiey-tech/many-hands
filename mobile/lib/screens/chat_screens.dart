import 'package:flutter/material.dart';

import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/dates.dart';
import '../models.dart';
import '../ui/nav.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'home_screen.dart' show topActions;

/// The Chat tab: public rooms and private messages.
class ChatHubScreen extends StatelessWidget {
  const ChatHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Chat'),
          actions: topActions(context),
          bottom: const TabBar(tabs: [Tab(text: 'Rooms'), Tab(text: 'Messages')]),
        ),
        body: const TabBarView(children: [_RoomsList(), _ConversationsList()]),
      ),
    );
  }
}

// ---- Rooms ----

class _RoomsList extends StatefulWidget {
  const _RoomsList();
  @override
  State<_RoomsList> createState() => _RoomsListState();
}

class _RoomsListState extends State<_RoomsList> {
  final _stream = api.roomsStream();

  Future<void> _newRoom() async {
    final id = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => const _NewRoomSheet());
    if (id != null && mounted) openRoom(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return StreamBuilder<List<ChatRoom>>(
      stream: _stream,
      builder: (context, snap) {
        final rooms = [generalRoom, ...?snap.data];
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          const PageHeader(title: 'Community chat.', lede: 'Public rooms everyone in the community can read and join. For private talks, use Messages.'),
          for (final room in rooms)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: Avatar(id: room.id, name: room.name, size: 46),
              title: Text('# ${room.name}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(room.description.isEmpty ? 'Started by ${Store.of(context).nameOf(room.createdBy)}' : room.description,
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openRoom(context, room.id),
            ),
          if (snap.hasError) Padding(padding: const EdgeInsets.all(16), child: ErrorNote(api.friendlyError(snap.error!))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              FilledButton.icon(onPressed: _newRoom, icon: const Icon(Icons.add), label: const Text('Start a new room')),
              const SizedBox(height: 8),
              Text('Anyone can start a room. Its creator or an admin can close it.', style: TextStyle(color: muted, fontSize: 13)),
            ]),
          ),
        ]);
      },
    );
  }
}

class _NewRoomSheet extends StatefulWidget {
  const _NewRoomSheet();
  @override
  State<_NewRoomSheet> createState() => _NewRoomSheetState();
}

class _NewRoomSheetState extends State<_NewRoomSheet> with ActionState {
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final uid = Store.of(context).uid;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Start a new room', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        VoiceTextField(controller: _name, label: 'Room name', hint: 'e.g. Park cleanup crew', maxLength: api.maxRoomNameLength, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        VoiceTextField(controller: _description, label: "What's it for? (optional)", maxLength: api.maxRoomDescriptionLength, maxLines: 3),
        ErrorNote(error),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: busy || _name.text.trim().isEmpty
              ? null
              : () async {
                  final id = await run(() => api.createRoom(uid, _name.text, _description.text));
                  if (id != null && context.mounted) Navigator.pop(context, id);
                },
          child: const Text('Create room'),
        ),
      ]),
    );
  }
}

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key, required this.roomId});
  final String roomId;
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> with ActionState {
  late final _room = api.roomStream(widget.roomId);
  late final _messages = api.roomMessages(widget.roomId);

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    return StreamBuilder<ChatRoom?>(
      stream: _room,
      builder: (context, roomSnap) {
        final room = roomSnap.data;
        if (roomSnap.connectionState != ConnectionState.waiting && room == null) {
          return Scaffold(appBar: pageBar(context, selfKey: 'room:${widget.roomId}', selfLabel: 'Closed room', up: tabRootLink(chatTab, 'Chat')), body: const PageHeader(title: 'This room was closed.', lede: 'Its creator or an admin closed it.'));
        }
        final canClose = room != null && !room.builtIn && (room.createdBy == store.uid || store.isAdmin);
        return Scaffold(
          appBar: pageBar(
            context,
            selfKey: 'room:${widget.roomId}',
            selfLabel: room == null ? 'Chat room' : '#${room.name}',
            up: tabRootLink(chatTab, 'Chat'),
            title: Text(room == null ? 'Chat' : '# ${room.name}'),
            actions: [
              if (canClose)
                LabeledAction(
                  icon: Icons.delete_outline,
                  label: 'Close room',
                  danger: true,
                  onPressed: () async {
                    if (!await confirmAction(context, 'Close this room for everyone? Its messages stay hidden.', confirm: 'Close room')) return;
                    final ok = await run(() async {
                      await api.deleteRoom(widget.roomId);
                      return true;
                    });
                    if (ok == true && context.mounted) Navigator.pop(context);
                  },
                ),
            ],
          ),
          body: MessageThread(
            messages: _messages,
            placeholder: room == null ? 'Message' : 'Message #${room.name}',
            send: (text) => api.sendRoomMessage(widget.roomId, store.uid, text),
            canDelete: (m) => m.senderId == store.uid || store.isAdmin,
            delete: (m) => api.deleteRoomMessage(widget.roomId, m.id),
            intro: room?.description,
            topError: error,
          ),
        );
      },
    );
  }
}

// ---- Direct messages ----

class _ConversationsList extends StatefulWidget {
  const _ConversationsList();
  @override
  State<_ConversationsList> createState() => _ConversationsListState();
}

class _ConversationsListState extends State<_ConversationsList> {
  late final _stream = api.conversationsFor(Store.read(context).uid);

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final muted = Tones.of(context).muted;
    return StreamBuilder<List<Conversation>>(
      stream: _stream,
      builder: (context, snap) {
        final conversations = snap.data ?? const <Conversation>[];
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          const PageHeader(title: 'Messages.', lede: 'Private one-to-one conversations. Start one from anyone\'s profile.'),
          if (snap.hasError) Padding(padding: const EdgeInsets.all(16), child: ErrorNote(api.friendlyError(snap.error!))),
          if (snap.hasData && conversations.isEmpty) const EmptyNote('No conversations yet. Open someone in Members and tap Message.'),
          for (final c in conversations)
            () {
              final otherId = c.participantIds.firstWhere((id) => id != store.uid, orElse: () => '');
              final name = store.nameOf(otherId);
              final preview = c.lastMessage.isEmpty ? 'No messages yet' : '${c.lastSenderId == store.uid ? 'You: ' : ''}${c.lastMessage}';
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                leading: Avatar(id: otherId, name: name, size: 46),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(c.updatedAt == null ? '' : formatWhen(c.updatedAt).split(',').first, style: TextStyle(color: muted, fontSize: 12)),
                onTap: () => openConversation(context, c.id),
              );
            }(),
        ]);
      },
    );
  }
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.conversationId});
  final String conversationId;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  late final _messages = api.conversationMessages(widget.conversationId);

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final otherId = widget.conversationId.split('~').map(Uri.decodeComponent).firstWhere((id) => id != store.uid, orElse: () => '');
    final name = store.nameOf(otherId);
    return Scaffold(
      appBar: pageBar(
        context,
        selfKey: 'conversation:${widget.conversationId}',
        selfLabel: name,
        up: tabRootLink(chatTab, 'Chat'),
        title: InkWell(
          onTap: () => openMember(context, otherId),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Avatar(id: otherId, name: name, size: 30), const SizedBox(width: 8), Flexible(child: Text(name))]),
        ),
      ),
      body: MessageThread(
        messages: _messages,
        placeholder: 'Message $name',
        send: (text) => api.sendDirectMessage(widget.conversationId, store.uid, text),
        canDelete: (_) => false,
      ),
    );
  }
}

// ---- Shared message thread ----

class MessageThread extends StatefulWidget {
  const MessageThread({
    super.key,
    required this.messages,
    required this.placeholder,
    required this.send,
    required this.canDelete,
    this.delete,
    this.intro,
    this.topError,
  });

  final Stream<List<Message>> messages;
  final String placeholder;
  final Future<void> Function(String text) send;
  final bool Function(Message) canDelete;
  final Future<void> Function(Message)? delete;
  final String? intro;
  final String? topError;

  @override
  State<MessageThread> createState() => _MessageThreadState();
}

class _MessageThreadState extends State<MessageThread> with ActionState {
  final _draft = TextEditingController();

  void _send() {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    run(() async {
      await widget.send(text);
      _draft.clear();
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    final tones = Tones.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Expanded(
        child: StreamBuilder<List<Message>>(
          stream: widget.messages,
          builder: (context, snap) {
            if (snap.hasError) return Padding(padding: const EdgeInsets.all(16), child: ErrorNote(api.friendlyError(snap.error!)));
            if (!snap.hasData) return const Loading();
            final messages = snap.data!.reversed.toList();
            if (messages.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(widget.intro?.isNotEmpty == true ? '${widget.intro}\n\nNo messages yet. Say hello.' : 'No messages yet. Say hello.',
                      textAlign: TextAlign.center, style: TextStyle(color: tones.muted)),
                ),
              );
            }
            return ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final m = messages[i];
                final mine = m.senderId == store.uid;
                final bubble = Container(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: mine ? scheme.primary : tones.card, borderRadius: BorderRadius.circular(18)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!mine)
                      Text(store.nameOf(m.senderId), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: tones.muted)),
                    Text(m.text, style: TextStyle(fontSize: 16, color: mine ? scheme.onPrimary : null)),
                    const SizedBox(height: 2),
                    Text(formatWhen(m.createdAt),
                        style: TextStyle(fontSize: 11, color: mine ? scheme.onPrimary.withValues(alpha: 0.75) : tones.muted)),
                  ]),
                );
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onLongPress: widget.canDelete(m) && widget.delete != null
                        ? () async {
                            if (await confirmAction(context, 'Delete this message?')) run(() => widget.delete!(m));
                          }
                        : null,
                    child: bubble,
                  ),
                );
              },
            );
          },
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(children: [
            ErrorNote(widget.topError ?? error),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: VoiceTextField(
                  controller: _draft,
                  hint: widget.placeholder,
                  maxLength: api.maxMessageLength,
                  minLines: 1,
                  maxLines: 5,
                  micLabel: 'Dictate a message',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: busy || _draft.text.trim().isEmpty ? null : _send,
                icon: const Icon(Icons.send),
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }
}
