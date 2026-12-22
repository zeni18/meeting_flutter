import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import '../../shared/social.dart';

class InboxPage extends ConsumerStatefulWidget {
  const InboxPage({super.key});
  @override
  ConsumerState<InboxPage> createState() => _InboxState();
}

class _InboxState extends ConsumerState<InboxPage> {
  int tab = 0;
  bool showBanner = true;
  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadProvider);
    final notifier = ref.read(unreadProvider.notifier);
    return SocialBackground(
      child: Column(
        children: [
          SocialTabs(
            const ['消息', '联系人'],
            tab,
            (i) => setState(() => tab = i),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz),
              onSelected: (key) {
                if (key == 'read') {
                  notifier.clearMessages();
                } else {
                  context.push('/search');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'read', child: Text('全部已读')),
                PopupMenuItem(value: 'search', child: Text('搜索用户')),
              ],
            ),
            badge: unread.any((k) => k != 'square'),
          ),
          if (tab == 0 && showBanner && useMock)
            Container(
              height: 37,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.only(left: 13, right: 8),
              decoration: BoxDecoration(
                color: const Color(0xff40205a),
                borderRadius: BorderRadius.circular(23),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '开启权限，不错过任何一个关心你的人',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => notice(context, '演示模式不会申请系统通知权限'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xff79236f),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        '去开启',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xffff81de),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭提醒',
                    constraints: const BoxConstraints.tightFor(width: 30),
                    padding: EdgeInsets.zero,
                    onPressed: () => setState(() => showBanner = false),
                    icon: Image.asset(
                      'assets/ui/ic_msg_notice_close.webp',
                      width: 13,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Result(
              ref.watch(conversationsProvider),
              () => ref.invalidate(conversationsProvider),
              (items) {
                if (tab == 1) {
                  final sorted = items.map((e) => e.peer).toList()
                    ..sort((a, b) => a.name.compareTo(b.name));
                  return ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('最近联系', style: TextStyle(color: muted)),
                      ),
                      for (final p in sorted)
                        ListTile(
                          leading: Avatar(p, size: 43),
                          title: Text(p.name),
                          onTap: () => context.push('/user/${p.id}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.chat_bubble_outline_rounded),
                            onPressed: () => context.push('/chat/${p.id}'),
                          ),
                        ),
                      if (sorted.isEmpty) const Center(child: Text('暂无联系人')),
                    ],
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(conversationsProvider.future),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      if (useMock)
                        _ThreadRow(
                          name: '系统通知',
                          text: '欢迎来到花选，来听听大家的声音吧',
                          time: '3分钟前',
                          unread: unread.contains('system'),
                          onTap: () {
                            notifier.read('system');
                            showModalBottomSheet<void>(
                              context: context,
                              builder: (_) => const SafeArea(
                                child: ListTile(
                                  contentPadding: EdgeInsets.all(24),
                                  title: Text('系统通知'),
                                  subtitle: Text('欢迎来到花选，来听听大家的声音吧'),
                                ),
                              ),
                            );
                          },
                        ),
                      for (final c in items)
                        _ThreadRow(
                          name: c.peer.name,
                          text: c.lastMessage.text,
                          time: TimeOfDay.fromDateTime(
                            c.lastMessage.sentAt.toLocal(),
                          ).format(context),
                          unread: unread.contains(c.peer.id),
                          avatar: Avatar(c.peer, size: 52, showOnline: false),
                          onTap: () => context.push('/chat/${c.peer.id}'),
                        ),
                      if (items.isEmpty)
                        RetryView(
                          '还没有会话，去听听大家的声音吧',
                          () => context.go('/home'),
                          label: '去首页',
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreadRow extends StatelessWidget {
  const _ThreadRow({
    required this.name,
    required this.text,
    required this.time,
    required this.unread,
    required this.onTap,
    this.avatar,
  });
  final String name, text, time;
  final bool unread;
  final VoidCallback onTap;
  final Widget? avatar;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      height: 82,
      margin: const EdgeInsets.only(left: 11),
      padding: const EdgeInsets.only(left: 6, right: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(width: .5, color: Colors.white12)),
      ),
      child: Row(
        children: [
          avatar ??
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xfff54472), Color(0xffffb2ba)],
                  ),
                ),
                child: const Icon(Icons.notifications_rounded, size: 30),
              ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 16,
                          color: avatar == null
                              ? const Color(0xffff68e8)
                              : Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (avatar == null)
                      Container(
                        margin: const EdgeInsets.only(left: 5),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xffff4265),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text('官方', style: TextStyle(fontSize: 10)),
                      ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  text,
                  style: const TextStyle(fontSize: 13, color: Colors.white60),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                time,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
              const SizedBox(height: 13),
              if (unread) const CountBadge(1) else const SizedBox(height: 13),
            ],
          ),
        ],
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(unreadProvider.notifier).read(widget.peer);
    });
  }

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
