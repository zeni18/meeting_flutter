import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';

class InboxPage extends ConsumerWidget {
  const InboxPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('消息')),
    body: Result(
      ref.watch(conversationsProvider),
      () => ref.invalidate(conversationsProvider),
      (items) => items.isEmpty
          ? RetryView(
              '还没有会话，去听听大家的声音吧',
              () => context.go('/home'),
              label: '去首页',
            )
          : RefreshIndicator(
              onRefresh: () => ref.refresh(conversationsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  for (final c in items)
                    ListTile(
                      onTap: () => context.push('/chat/${c.peer.id}'),
                      leading: Avatar(c.peer),
                      title: Text(c.peer.name),
                      subtitle: Text(
                        c.lastMessage.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        TimeOfDay.fromDateTime(c.lastMessage.sentAt.toLocal())
                            .format(context),
                      ),
                    ),
                ],
              ),
            ),
    ),
  );
}

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage(this.peer, {super.key});
  final String peer;
  @override
  ConsumerState<ChatPage> createState() => _ChatState();
}

class _ChatState extends ConsumerState<ChatPage> {
  final input = TextEditingController();
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy || input.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await ref.read(repositoryProvider).send(widget.peer, input.text.trim());
      if (!mounted) return;
      input.clear();
      ref.invalidate(messagesProvider(widget.peer));
      ref.invalidate(conversationsProvider);
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = messagesProvider(widget.peer);
    final name = ref.watch(profileProvider(widget.peer)).value?.name;
    return Scaffold(
      appBar: AppBar(title: Text(name ?? '聊天')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Result(
                ref.watch(provider),
                () => ref.invalidate(provider),
                (list) {
                  if (list.isEmpty) {
                    return const Center(
                      child: Text('打个招呼吧', style: TextStyle(color: muted)),
                    );
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final m = list[list.length - 1 - index];
                      final mine =
                          m.senderId == ref.read(sessionProvider).user?.id;
                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * .72,
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xff7345c4) : panel,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(m.text),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      enabled: !busy,
                      onSubmitted: (_) => send(),
                      maxLength: 500,
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: '说点什么…',
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : send,
                    child: const Text('发送'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
