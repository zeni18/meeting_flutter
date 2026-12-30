import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';
import '../../shared/social.dart';
import '../../shared/models.dart';
import '../discovery/room_gifts.dart';
import '../discovery/gift_stage.dart';
import '../discovery/room_art.dart' show RoomBadge, RoomRank;
import 'media_device.dart';

import '../operations/hub.dart' show serviceOrder;
import '../operations/ledger.dart';

part 'chat_controls.dart';
part 'quick_replies.dart';
part 'chat_media.dart';
part 'inbox_dialogs.dart';
part 'chat_dialogs.dart';
part 'chat_details.dart';

Widget notificationsPage() => const _NotifySettings();
Widget quickRepliesPage() => const _QuickPage();
Widget blackListPage() => Consumer(
  builder: (context, ref, _) {
    final blocked = ref
        .watch(_settings)
        .where((k) => k.startsWith('blocked-'))
        .map((k) => k.substring(8))
        .toList();
    return Scaffold(
      appBar: _appBar(context, '我的黑名单'),
      body: blocked.isEmpty
          ? const Center(child: Text('暂无拉黑的用户'))
          : ListView(
              children: [
                for (final id in blocked)
                  ListTile(
                    title: Text(
                      ref.watch(profileProvider(id)).asData?.value.name ?? id,
                    ),
                    trailing: TextButton(
                      onPressed: () =>
                          ref.read(_settings.notifier).toggle('blocked-$id'),
                      child: const Text('解除拉黑'),
                    ),
                  ),
              ],
            ),
    );
  },
);

class InboxPage extends ConsumerStatefulWidget {
  const InboxPage({super.key});
  @override
  ConsumerState<InboxPage> createState() => _InboxState();
}

class _InboxState extends ConsumerState<InboxPage> {
  final welcomeTime = DateTime.now().subtract(const Duration(minutes: 90));
  int tab = 0;
  bool showBanner = true;
  bool batch = false, explained = false, systemDeleted = false;
  final selected = <String>{}, pinned = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          useMock &&
          ModalRoute.of(context)?.isCurrent == true &&
          !ref.read(_settings).contains('允许消息通知') &&
          !ref.read(ledgerProvider).on('开启勿扰') &&
          ref.read(unreadProvider).messageTotal > 0) {
        prompt();
      }
    });
  }

  Future<void> prompt() async {
    if (await _notificationPrompt(context) == true && mounted) settings();
  }

  void settings() => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const _NotifySettings()));
  void endBatch() => setState(() {
    batch = false;
    selected.clear();
  });
  Future<void> manage() async {
    final option = await _manageInbox(context);
    if (!mounted || option == null) return;
    switch (option) {
      case '设置通知':
        settings();
      case '清除未读':
        if (await _confirm(context, '清除未读', '确定将所有会话标为已读吗？') && mounted) {
          ref.read(unreadProvider.notifier).clearMessages();
        }
      case '批量删除':
        setState(() {
          batch = true;
          selected.clear();
        });
        if (!explained) {
          explained = true;
          await _confirm(
            context,
            '批量操作提示',
            '勾选左侧复选框可批量管理会话。\n点击头像或内容区域，可进入聊天查看历史消息。',
            action: '我知道了',
            info: true,
            alignment: const Alignment(0, -.145),
          );
        }
    }
  }

  Future<void> remove(Set<String> ids) async {
    if (!useMock) {
      notice(context, '删除会话服务尚未接入');
      return;
    }
    if (!await _confirm(
          context,
          '删除会话',
          '确定删除选中的 ${ids.length} 个本地会话和聊天记录吗？',
          action: '删除',
        ) ||
        !mounted) {
      return;
    }
    try {
      await ref
          .read(repositoryProvider)
          .deleteLocalChats(ids.where((id) => id != 'system').toList());
      if (!mounted) return;
      for (final id in ids) {
        ref.read(unreadProvider.notifier).read(id);
        ref.invalidate(messagesProvider(id));
      }
      ref.invalidate(conversationsProvider);
      pinned.removeAll(ids);
      if (ids.contains('system')) systemDeleted = true;
      endBatch();
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    }
  }

  Future<void> rowMenu(BuildContext ctx, String id) async {
    final choice = await _contextActions(ctx, [
      pinned.contains(id) ? '取消置顶' : '置顶',
      '删除',
    ], bubble: false);
    if (!mounted || choice == null) return;
    if (choice == '删除') {
      await remove({id});
      return;
    }
    setState(() {
      if (!pinned.add(id)) pinned.remove(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadProvider);
    final notifier = ref.read(unreadProvider.notifier);
    final s = _scale(context);
    final notifications = ref.watch(_settings);
    return PopScope(
      canPop: !batch,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && batch) endBatch();
      },
      child: SocialBackground(
        child: Column(
          children: [
            SocialTabs(
              const ['消息', '联系人'],
              tab,
              (i) => setState(() {
                tab = i;
                batch = false;
                selected.clear();
              }),
              IconButton(
                tooltip: tab == 0 ? '消息管理' : '搜索用户',
                icon: const Icon(
                  Icons.more_horiz,
                  size: 29,
                  color: Colors.white,
                ),
                onPressed: () {
                  if (tab == 1) {
                    context.push('/search');
                  } else {
                    manage();
                  }
                },
              ),
              badge: unread.messageTotal > 0,
              inbox: true,
            ),
            if (tab == 0 &&
                showBanner &&
                useMock &&
                !notifications.contains('允许消息通知'))
              Container(
                height: 37,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: const EdgeInsets.only(left: 13, right: 3),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff57398e), Color(0xff48206c)],
                  ),
                  borderRadius: BorderRadius.circular(23),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: Text(
                          '开启权限，不错过任何一个关心你的人',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 12.75,
                            letterSpacing: 0,
                            height: 1.15,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: prompt,
                      child: Container(
                        width: 59,
                        height: 23.5,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xffef65ff), Color(0xffed25ff)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Text(
                          '去开启',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            height: 1,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭提醒',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(width: 38),
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => showBanner = false),
                      icon: Image.asset(
                        'assets/ui/ic_msg_notice_close.webp',
                        width: 19,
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
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                              ),
                              onPressed: () => context.push('/chat/${p.id}'),
                            ),
                          ),
                        if (sorted.isEmpty) const Center(child: Text('暂无联系人')),
                      ],
                    );
                  }
                  final reminder = ref.watch(
                    ledgerProvider.select(
                      (b) => (b.number('提醒时间'), b.value('系统提醒')),
                    ),
                  );
                  final noticeTime = reminder.$1 == 0
                      ? welcomeTime
                      : DateTime.fromMillisecondsSinceEpoch(reminder.$1);
                  final all = <Conversation?>[...items];
                  if (useMock &&
                      (all.isNotEmpty || reminder.$1 > 0) &&
                      !systemDeleted) {
                    final pos = items.indexWhere(
                      (c) => c.lastMessage.sentAt.isBefore(noticeTime),
                    );
                    all.insert(pos < 0 ? all.length : pos, null);
                  }
                  bool isPinned(Conversation? c) =>
                      pinned.contains(c?.peer.id ?? 'system');
                  final rows = [
                    ...all.where(isPinned),
                    ...all.where((c) => !isPinned(c)),
                  ];
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(conversationsProvider.future),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: rows.isEmpty ? 1 : rows.length,
                      itemBuilder: (context, i) {
                        if (rows.isEmpty) {
                          return Padding(
                            padding: EdgeInsets.only(
                              top: MediaQuery.sizeOf(context).height * .16,
                            ),
                            child: Column(
                              children: [
                                _image('bg_empty', 140),
                                const SizedBox(height: 18),
                                RetryView(
                                  '还没有会话，去听听大家的声音吧',
                                  () => context.go('/home'),
                                  label: '去首页',
                                ),
                              ],
                            ),
                          );
                        }
                        final c = rows[i];
                        final id = c?.peer.id ?? 'system';
                        final welcome = reminder.$2.isEmpty
                            ? '欢迎来到花选，来听听大家的声音吧'
                            : reminder.$2;
                        final row = _ThreadRow(
                          peer: c?.peer,
                          text: c?.lastMessage.text ?? welcome,
                          time: c?.lastMessage.sentAt ?? noticeTime,
                          unread: unread[id] ?? 0,
                          onTap: () {
                            if (c != null) {
                              context.push('/chat/$id');
                              return;
                            }
                            notifier.read('system');
                            showModalBottomSheet<void>(
                              context: context,
                              builder: (_) => SafeArea(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(24),
                                  title: const Text('系统通知'),
                                  subtitle: Text(welcome),
                                ),
                              ),
                            );
                          },
                        );
                        return Row(
                          children: [
                            if (batch)
                              GestureDetector(
                                key: ValueKey('select-$id'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() {
                                  if (!selected.add(id)) selected.remove(id);
                                }),
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    16 * s,
                                    20 * s,
                                    2 * s,
                                    20 * s,
                                  ),
                                  child: Container(
                                    width: 20 * s,
                                    height: 20 * s,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: selected.contains(id)
                                          ? _buttonGradient
                                          : null,
                                      border: Border.all(color: Colors.white38),
                                    ),
                                    child: selected.contains(id)
                                        ? Icon(
                                            Icons.check,
                                            size: 15 * s,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Builder(
                                builder: (ctx) => GestureDetector(
                                  onLongPress: batch
                                      ? null
                                      : () => rowMenu(ctx, id),
                                  child: ColoredBox(
                                    color: pinned.contains(id)
                                        ? const Color(0x185f60ff)
                                        : Colors.transparent,
                                    child: row,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            if (batch)
              Container(
                color: const Color(0xff220b32),
                height: 56 * s,
                padding: EdgeInsets.symmetric(horizontal: 16 * s),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: endBatch,
                      child: Text('取消', style: _font(13 * s)),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffff5a60),
                        disabledBackgroundColor: const Color(0xffff5a60),
                        disabledForegroundColor: Colors.white,
                        foregroundColor: Colors.white,
                      ).copyWith(overlayColor: phoneOverlay),
                      onPressed: selected.isEmpty
                          ? null
                          : () => remove({...selected}),
                      child: Text('删除(${selected.length})'),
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

String _messageTime(DateTime value) {
  final now = DateTime.now();
  final local = value.toLocal();
  final minutes = now.difference(local).inMinutes;
  if (minutes <= 0) return '刚刚';
  if (minutes < 60) return '$minutes分钟前';
  String pad(int n) => n.toString().padLeft(2, '0');
  final day = DateUtils.dateOnly(now);
  final date = DateUtils.dateOnly(local);
  final clock = '${pad(local.hour)}:${pad(local.minute)}';
  if (date == day) return '今天 $clock';
  if (date == DateUtils.addDaysToDate(day, -1)) return '昨天 $clock';
  return '${local.year == now.year ? '' : '${local.year}/'}${pad(local.month)}/${pad(local.day)} $clock';
}

class _ThreadRow extends ConsumerWidget {
  const _ThreadRow({
    this.peer,
    required this.text,
    required this.time,
    required this.unread,
    required this.onTap,
  });
  final Profile? peer;
  final String text;
  final DateTime time;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = peer;
    final alias = p == null ? null : ref.watch(_notes)[p.id]?.name;
    final s = (MediaQuery.sizeOf(context).width / 375).clamp(.77, 1.18);
    final rank = useMock
        ? switch (p?.id) {
            'u1' || 'u2' => RoomRank.silver,
            'u3' => RoomRank.star,
            'u5' => RoomRank.bronze,
            'u6' => RoomRank.rookie,
            _ => null,
          }
        : null;
    final special =
        p == null || rank == RoomRank.star || rank == RoomRank.rookie;
    return InkWell(
      key: ValueKey('inbox-${p?.id ?? "system"}'),
      onTap: onTap,
      child: Container(
        height: 78.5 * s,
        margin: EdgeInsets.only(left: 10 * s),
        padding: EdgeInsets.only(left: 6 * s, right: 16 * s),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(width: .4, color: Color(0x10ffffff)),
          ),
        ),
        child: Row(
          children: [
            if (p == null)
              ClipOval(
                child: Image.asset(
                  'assets/ui/inbox_system.png',
                  width: 50 * s,
                  height: 50 * s,
                  excludeFromSemantics: true,
                ),
              )
            else if (useMock && p.id == 'u4')
              Transform.translate(
                offset: Offset(0, -6.25 * s),
                child: CrownedPortrait(p.avatar, diameter: 50 * s),
              )
            else
              Portrait(p.avatar, 50 * s),
            SizedBox(width: 12.5 * s),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                alias != null && alias.isNotEmpty
                                    ? alias
                                    : p?.name ?? '系统通知',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    _font(
                                      16 * s,
                                      special ? const Color(0xffbd2ada) : _ink,
                                    ).copyWith(
                                      leadingDistribution:
                                          TextLeadingDistribution.even,
                                    ),
                              ),
                            ),
                            SizedBox(width: 5 * s),
                            if (rank != null) RoomBadge(rank, scale: 1.09 * s),
                            if (p == null)
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6 * s,
                                  vertical: 1 * s,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xffff499c),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '官方',
                                  style: _font(
                                    10 * s,
                                    Colors.white,
                                  ).copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: 6 * s),
                      Padding(
                        padding: EdgeInsets.only(bottom: 1.5 * s),
                        child: Text(
                          _messageTime(time),
                          style: _font(11 * s, const Color(0xff919aa7))
                              .copyWith(
                                fontFamily: 'BadgeDigits',
                                fontFamilyFallback: const ['Roboto'],
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.5 * s),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _font(13 * s, const Color(0xff919aa7))
                              .copyWith(
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                        ),
                      ),
                      if (unread > 0)
                        Padding(
                          padding: EdgeInsets.only(top: 3 * s),
                          child: CountBadge(unread),
                        ),
                    ],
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

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage(this.peer, {super.key});
  final String peer;
  @override
  ConsumerState<ChatPage> createState() => _ChatState();
}

const _ink = Color(0xffeae6ff);
const _pink = Color(0xffee60f8);
const _chatBg = Color(0xff140023);
const _buttonGradient = LinearGradient(
  colors: [Color(0xfff62fff), Color(0xff7946ff)],
);
TextStyle _font(double size, [Color color = _ink]) => TextStyle(
  fontSize: size,
  height: 1.2,
  color: color,
  letterSpacing: 0,
  fontWeight: FontWeight.w400,
);
Widget _image(String name, double size) => Image.asset(
  'assets/ui/$name.webp',
  width: size,
  height: size,
  fit: BoxFit.contain,
  excludeFromSemantics: true,
);

class _ChatState extends ConsumerState<ChatPage> {
  final input = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  bool busy = false, voice = false, faces = false;
  String? get alias {
    final name = ref.read(_notes)[widget.peer]?.name;
    return name == null || name.isEmpty ? null : name;
  }

  bool get blocked => ref.read(_settings).contains('blocked-${widget.peer}');
  bool get requested => ref.read(_settings).contains('friend-${widget.peer}');
  Future<void> befriend(Profile peer) async {
    dismiss();
    if (requested) {
      notice(context, '已申请，等待对方回应（本地演示）');
      return;
    }
    if (await _friendDialog(
          context,
          peer,
          ref.read(sessionProvider).user?.avatar ?? 7,
        ) &&
        mounted) {
      ref.read(_settings.notifier).toggle('friend-${widget.peer}');
      notice(context, '仅模拟申请，未送礼或扣费');
    }
  }

  void call(Profile peer) {
    dismiss();
    _callDialog(context, peer);
  }

  Future<void> warmth(Profile peer, int score) async {
    dismiss();
    final result = await _warmthPanel(
      context,
      peer,
      ref.read(sessionProvider).user,
      score,
    );
    if (!mounted || result == null) return;
    switch (result) {
      case '好友':
        await befriend(peer);
      case '语音通话':
        call(peer);
      case '互赠礼物':
        await gift(peer);
      case '互发私信':
        setState(() => voice = false);
        focus.requestFocus();
      case '进入同一房间互动':
        context.go('/home');
    }
  }

  Future<void> messageMenu(BuildContext anchor, Message message) async {
    if (!useMock && message.type != 'text') return;
    final choice = await _contextActions(anchor, [
      if (message.type == 'text') '复制',
      if (useMock) '删除',
    ], bubble: true);
    if (choice == null || !mounted) return;
    if (choice == '复制') {
      await Clipboard.setData(ClipboardData(text: message.text));
      if (mounted) notice(context, '已复制');
    } else if (await _confirm(context, '删除消息', '确定删除这条本地消息吗？', action: '删除') &&
        mounted) {
      try {
        await ref
            .read(repositoryProvider)
            .deleteLocalMessage(widget.peer, message.id);
        if (!mounted) return;
        ref.invalidate(messagesProvider(widget.peer));
        ref.invalidate(conversationsProvider);
      } catch (e) {
        if (mounted) notice(context, errorText(e));
      }
    }
  }

  final peerAnchor = GlobalKey();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(unreadProvider.notifier).read(widget.peer);
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    focus.dispose();
    input.dispose();
    super.dispose();
  }

  void dismiss() {
    focus.unfocus();
    if (faces) setState(() => faces = false);
  }

  void switchMode({required bool audio}) {
    final keyboard = audio ? voice : faces;
    if (!keyboard) focus.unfocus();
    setState(() {
      voice = audio && !keyboard;
      faces = !audio && !keyboard;
    });
    if (keyboard) focus.requestFocus();
  }

  void fill(String text) {
    dismiss();
    setState(() => voice = false);
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> pickPhoto(bool camera) async {
    if (busy) return;
    if (!useMock) {
      notice(context, '图片上传尚未接入');
      return;
    }
    dismiss();
    try {
      final url = await ref.read(mediaDeviceProvider).pick(camera);
      if (!mounted || url == null) return;
      final confirmed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => _PhotoViewer(url, confirm: true),
          fullscreenDialog: true,
        ),
      );
      if (mounted && confirmed == true) await sendMedia(url, null);
    } catch (_) {
      if (mounted) notice(context, camera ? '无法拍照，请检查相机权限' : '无法打开照片，请检查相册权限');
    }
  }

  Future<void> sendMedia(String url, int? seconds) async {
    if (!mounted || busy || !useMock) return;
    final repo = ref.read(repositoryProvider);
    await submit(
      () => repo.sendLocalMedia(widget.peer, url, voiceSeconds: seconds),
    );
  }

  Future<void> send([String? suggested]) async {
    final text = (suggested ?? input.text).trim();
    if (text.isEmpty || busy) return;
    if (suggested != null && !useMock) {
      fill(text);
      return;
    }
    final repo = ref.read(repositoryProvider);
    await submit(
      () => repo.send(widget.peer, text),
      draft: suggested == null ? text : null,
    );
  }

  Future<bool> submit(
    Future<Message> Function() request, {
    String? draft,
  }) async {
    setState(() => busy = true);
    try {
      await request();
      if (!mounted) return true;
      if (draft != null && input.text.trim() == draft) input.clear();
      ref.invalidate(messagesProvider(widget.peer));
      ref.invalidate(conversationsProvider);
      if (scroll.hasClients) scroll.jumpTo(0);
      return true;
    } catch (e) {
      if (mounted) notice(context, errorText(e));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> gift(Profile peer) async {
    dismiss();
    if (busy || blocked) return;
    await GiftStage.of(context).direct(
      peer,
      anchor: peerAnchor,
      deliver: (sent) async {
        if (!mounted || busy || blocked) return false;
        final repo = ref.read(repositoryProvider);
        return submit(
          () => repo.send(peer.id, '送出礼物「${sent.name}」×${sent.count}'),
        );
      },
    );
  }

  Future<void> options(Profile peer, List<Message> messages) async {
    dismiss();
    final s = (MediaQuery.sizeOf(context).width / 375).clamp(.82, 1.15);
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: .2),
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        Widget item(String text) => InkWell(
          onTap: () => Navigator.pop(ctx, text),
          child: SizedBox(
            height: 50 * s,
            child: Center(child: Text(text, style: _font(16 * s))),
          ),
        );
        Widget box(Widget child) => Material(
          color: const Color(0xff242138),
          borderRadius: BorderRadius.circular(15 * s),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(12 * s, 16, 12 * s, 72 * s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                box(
                  Column(
                    children: [
                      SizedBox(
                        height: 35 * s,
                        child: Center(
                          child: Text(
                            alias ?? peer.name,
                            style: _font(13 * s, Colors.white38),
                          ),
                        ),
                      ),
                      for (final text in [
                        '主页',
                        '搜索聊天记录',
                        '备注',
                        '举报',
                        blocked ? '解除拉黑' : '拉黑',
                      ]) ...[
                        const Divider(height: 1, color: Color(0x0bffffff)),
                        item(text),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 12 * s),
                box(item('取消')),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || choice == null || choice == '取消') return;
    switch (choice) {
      case '主页':
        context.push('/user/${widget.peer}');
      case '搜索聊天记录':
        final result = await showSearch<int?>(
          context: context,
          delegate: _HistorySearch(messages),
        );
        if (result != null && mounted) {
          final target = messages[result];
          if (!mounted) return;
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(target.senderId == peer.id ? peer.name : '我'),
              content: SingleChildScrollView(
                child: SelectableText(target.text),
              ),
            ),
          );
        }
      case '备注':
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => _NotePage(peer)),
        );
      case '举报':
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const _ReportPage()),
        );
      case '拉黑':
      case '解除拉黑':
        if (await _confirm(
              context,
              choice,
              blocked ? '恢复与对方的本地聊天？' : '拉黑后将无法向对方发送消息。仅对本地演示生效。',
              action: choice,
            ) &&
            mounted) {
          ref.read(_settings.notifier).toggle('blocked-${widget.peer}');
          setState(() {
            faces = false;
            voice = false;
          });
        }
    }
  }

  Widget top(Profile? p, double s, List<Message> messages) => Column(
    children: [
      SizedBox(
        height: 56 * s,
        child: Row(
          children: [
            SizedBox(width: 8 * s),
            IconButton(
              tooltip: '返回',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/message'),
              icon: _image('ic_nav_back_22', 22 * s),
              constraints: BoxConstraints.tightFor(
                width: 40 * s,
                height: 44 * s,
              ),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            if (p != null)
              GestureDetector(
                onTap: () => context.push('/user/${p.id}'),
                child: Portrait(p.avatar, 28 * s, key: peerAnchor),
              ),
            SizedBox(width: 8 * s),
            Expanded(
              child: Text(
                alias ?? p?.name ?? '聊天',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _font(
                  16 * s,
                  const Color(0xffdf23ef),
                ).copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (p != null && !blocked)
              GestureDetector(
                onTap: () {
                  if (!useMock) {
                    notice(context, '好友服务暂未接入');
                    return;
                  }
                  befriend(p);
                },
                child: Container(
                  height: 23 * s,
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: 8 * s),
                  decoration: BoxDecoration(
                    gradient: _buttonGradient,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    requested ? '已申请' : '加好友',
                    style: _font(12 * s, Colors.white),
                  ),
                ),
              ),
            SizedBox(
              width: 50 * s,
              child: IconButton(
                tooltip: '聊天菜单',
                onPressed: p == null ? null : () => options(p, messages),
                icon: Icon(Icons.more_horiz, color: Colors.white, size: 30 * s),
                padding: EdgeInsets.zero,
              ),
            ),
            SizedBox(width: 6 * s),
          ],
        ),
      ),
      Container(
        height: 23 * s,
        width: double.infinity,
        color: const Color(0xff200c2c),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '严禁交流违法违规内容 & 严禁添加微信QQ等联系方式',
            style: _font(12 * s, _pink),
          ),
        ),
      ),
    ],
  );

  Widget history(Profile p, List<Message> rows, double s) {
    final me = ref.watch(sessionProvider).user;
    final awaitingReply = rows.isNotEmpty && rows.last.senderId == p.id;
    final recommend =
        ref.watch(ledgerProvider.select((b) => b.on("开启灵感回复推荐", true))) &&
        !blocked &&
        (rows.isEmpty || (useMock && awaitingReply));
    final intro = _ProfileIntro(p, s);
    Widget bubble(int index) {
      final m = rows[index];
      final mine = m.senderId == me?.id;
      final who = mine ? me! : p;
      final showTime =
          index == 0 ||
          m.sentAt.difference(rows[index - 1].sentAt).inMinutes >= 5;
      return Column(
        children: [
          if (showTime)
            Padding(
              padding: EdgeInsets.only(top: 11 * s),
              child: Text(
                _messageTime(m.sentAt),
                style: _font(13 * s, const Color(0xff766883)),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(10 * s, 13 * s, 10 * s, 0),
            child: Row(
              textDirection: mine ? TextDirection.rtl : TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => context.push('/user/${who.id}'),
                  child: Stack(
                    children: [
                      Portrait(who.avatar, 38 * s),
                      if (who.verified)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 11 * s,
                            height: 11 * s,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: _buttonGradient,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'V',
                              style: _font(8 * s, Colors.white).copyWith(
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: 14 * s),
                Flexible(
                  child: Builder(
                    builder: (ctx) => GestureDetector(
                      onLongPress: () => messageMenu(ctx, m),
                      child: m.type == 'image' && useMock
                          ? _ChatPhoto(m.mediaUrl, s)
                          : Container(
                              key: ValueKey('bubble-${m.id}'),
                              constraints: BoxConstraints(
                                maxWidth: 242 * s,
                                minHeight: 38 * s,
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: 12 * s,
                                vertical: 9 * s,
                              ),
                              decoration: BoxDecoration(
                                color: mine
                                    ? const Color(0xff5931ae)
                                    : const Color(0xff39295b),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(
                                    mine ? 10 * s : 4 * s,
                                  ),
                                  topRight: Radius.circular(
                                    mine ? 4 * s : 10 * s,
                                  ),
                                  bottomLeft: Radius.circular(10 * s),
                                  bottomRight: Radius.circular(10 * s),
                                ),
                              ),
                              child: m.type == 'voice' && useMock
                                  ? _VoiceClip(
                                      m.mediaUrl,
                                      m.durationSeconds,
                                      s,
                                      mine: mine,
                                    )
                                  : _MessageBody(m.text, s),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Keep short threads beside the profile and pin suggestions to the composer.
    // Longer threads build only the visible messages, newest at scroll offset 0.
    if (rows.length <= 8) {
      return LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          reverse: rows.isNotEmpty,
          controller: scroll,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    intro,
                    for (int i = 0; i < rows.length; i++) bubble(i),
                  ],
                ),
                if (recommend)
                  Padding(
                    padding: EdgeInsets.only(top: 12 * s),
                    child: _Suggestions(
                      s,
                      send,
                      incoming: rows.lastOrNull?.text,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      reverse: true,
      controller: scroll,
      padding: EdgeInsets.zero,
      itemCount: rows.length + 1 + (recommend ? 1 : 0),
      itemBuilder: (_, i) {
        if (recommend && i == 0) {
          return Padding(
            padding: EdgeInsets.only(top: 12 * s),
            child: _Suggestions(s, send, incoming: rows.last.text),
          );
        }
        final index = rows.length - 1 - i + (recommend ? 1 : 0);
        return index < 0 ? intro : bubble(index);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final peer = ref.watch(profileProvider(widget.peer));
    ref.watch(_settings);
    ref.watch(_notes);
    final timeline = ref.watch(messagesProvider(widget.peer));
    final p = peer.value;
    return PopScope(
      canPop: !faces,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) dismiss();
      },
      child: Scaffold(
        backgroundColor: _chatBg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: LayoutBuilder(
                builder: (_, box) {
                  final s = (box.maxWidth / 375).clamp(.75, 1.25);
                  final showTools = box.maxHeight >= 260 * s;
                  return Stack(
                    children: [
                      Column(
                        children: [
                          top(p, s, timeline.value ?? const []),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: dismiss,
                              child: Result(
                                peer,
                                () => ref.invalidate(
                                  profileProvider(widget.peer),
                                ),
                                (person) => Result(
                                  timeline,
                                  () => ref.invalidate(
                                    messagesProvider(widget.peer),
                                  ),
                                  (list) => history(person, list, s),
                                ),
                              ),
                            ),
                          ),
                          if (blocked)
                            SafeArea(
                              child: TextButton(
                                onPressed: p == null
                                    ? null
                                    : () => options(p, timeline.value ?? []),
                                child: const Text('已拉黑，点击管理'),
                              ),
                            )
                          else ...[
                            if (showTools) _Shortcuts(s, fill, sendMedia),
                            _Composer(
                              onCall: p == null ? null : () => call(p),
                              pickPhoto: pickPhoto,
                              onRecord: sendMedia,
                              s: s,
                              input: input,
                              focus: focus,
                              busy: busy,
                              voice: voice,
                              faces: faces,
                              showTools: showTools,
                              onSend: send,
                              switchMode: switchMode,
                              onGift: p == null ? null : () => gift(p),
                              onFocus: () => setState(() => faces = false),
                            ),
                            if (faces && box.maxHeight >= 300 * s)
                              SizedBox(
                                height: (box.maxHeight - 250 * s).clamp(
                                  0.0,
                                  225 * s,
                                ),
                                child: _EmojiBoard(input, s),
                              ),
                          ],
                        ],
                      ),
                      if (useMock &&
                          p != null &&
                          !blocked &&
                          timeline.value?.isNotEmpty == true &&
                          showTools)
                        Positioned(
                          top: 67 * s,
                          right: 16 * s,
                          child: GestureDetector(
                            key: const Key('chat-warmth'),
                            onTap: () => warmth(p, timeline.value!.length),
                            child: _ChatWarmth(s, timeline.value!.length),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistorySearch extends SearchDelegate<int?> {
  _HistorySearch(this.rows) : super(searchFieldLabel: '搜索聊天记录');
  final List<Message> rows;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final matches = rows.indexed
        .where((e) => e.$2.text.contains(query))
        .toList()
        .reversed
        .toList();
    if (matches.isEmpty) return const Center(child: Text('暂无聊天记录'));
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (_, i) => ListTile(
        title: Text(matches[i].$2.text),
        onTap: () => close(context, matches[i].$1),
      ),
    );
  }
}
