part of 'chat.dart';

final _repliesProvider = NotifierProvider<_Replies, List<String>>(_Replies.new);
typedef _Clip = ({String url, int seconds});
final _clipsProvider = NotifierProvider<_Clips, List<_Clip>>(_Clips.new);

class _Clips extends Notifier<List<_Clip>> {
  @override
  List<_Clip> build() {
    ref.watch(sessionProvider.select((session) => session.user?.id));
    return [];
  }

  void add(_Clip value) => state = [...state, value];
  void remove(int index) => state = List.of(state)..removeAt(index);
}

class _Replies extends Notifier<List<String>> {
  @override
  List<String> build() {
    ref.watch(sessionProvider.select((session) => session.user?.id));
    return [];
  }

  void add(String value) => state = [...state, value];
  void remove(int index) => state = List.of(state)..removeAt(index);
}

class _Shortcuts extends ConsumerWidget {
  const _Shortcuts(this.s, this.fill, this.sendClip);
  final void Function(String, int) sendClip;
  final double s;
  final ValueChanged<String> fill;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replies = ref.watch(_repliesProvider);
    final clips = ref.watch(_clipsProvider);
    Widget pill(Widget child, VoidCallback tap) => GestureDetector(
      onTap: tap,
      child: Container(
        height: 24 * s,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff571074), Color(0xff3c0d5c)],
          ),
          borderRadius: BorderRadius.circular(16 * s),
        ),
        padding: EdgeInsets.symmetric(horizontal: 8 * s),
        child: child,
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(12 * s, 26 * s, 12 * s, 12 * s),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 24 * s,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final clip in clips)
                    Padding(
                      padding: EdgeInsets.only(right: 6 * s),
                      child: pill(
                        Row(
                          children: [
                            Icon(Icons.graphic_eq, size: 15 * s),
                            Text(' ${clip.seconds}″', style: _font(12 * s)),
                          ],
                        ),
                        () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('发送快捷语音？'),
                              content: _VoiceClip(clip.url, clip.seconds, s),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('取消'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('发送'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && context.mounted) {
                            sendClip(clip.url, clip.seconds);
                          }
                        },
                      ),
                    ),
                  for (final value in replies)
                    Padding(
                      padding: EdgeInsets.only(right: 6 * s),
                      child: pill(
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 160 * s),
                          child: Text(
                            value,
                            style: _font(12 * s),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        () => fill(value),
                      ),
                    ),
                ],
              ),
            ),
          ),
          pill(
            Row(
              children: [
                _image('icon_quick_reply_add', 12 * s),
                SizedBox(width: 5 * s),
                Text(
                  replies.isEmpty && clips.isEmpty ? '添加快捷回复' : '快捷回复',
                  style: _font(12 * s, Colors.white),
                ),
              ],
            ),
            () {
              FocusScope.of(context).unfocus();
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const _QuickPage()),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickPage extends ConsumerStatefulWidget {
  const _QuickPage();
  @override
  ConsumerState<_QuickPage> createState() => _QuickPageState();
}

class _QuickPageState extends ConsumerState<_QuickPage> {
  bool voice = false;
  Future<void> add() async {
    if (voice) {
      final clip = await showModalBottomSheet<_Clip>(
        context: context,
        backgroundColor: const Color(0xff1f1635),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('添加快捷语音', style: _font(17)),
                const SizedBox(height: 22),
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: _buttonGradient,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: _HoldToRecord(
                    1,
                    (url, seconds) =>
                        Navigator.pop(ctx, (url: url, seconds: seconds)),
                    label: '按住录制，松开保存',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (clip != null && mounted) ref.read(_clipsProvider.notifier).add(clip);
      return;
    }
    final value = await _editText(context, '添加快捷回复', '');
    if (!mounted || value == null || value.isEmpty) return;
    ref.read(_repliesProvider.notifier).add(value);
  }

  @override
  Widget build(BuildContext context) {
    final s = (MediaQuery.sizeOf(context).width / 375).clamp(.75, 1.25);
    final replies = ref.watch(_repliesProvider);
    final clips = ref.watch(_clipsProvider);
    Widget tab(bool audio) {
      final selected = audio == voice;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => voice = audio),
        child: SizedBox(
          width: 79 * s,
          height: 44 * s,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                audio ? '快捷语音' : '快捷文字',
                style: _font(
                  (selected ? 16 : 14) * s,
                  selected ? _pink : Colors.white54,
                ).copyWith(fontWeight: FontWeight.bold),
              ),
              if (selected)
                Positioned(
                  bottom: 7 * s,
                  child: Container(
                    width: 15 * s,
                    height: 3 * s,
                    decoration: BoxDecoration(
                      color: _pink,
                      borderRadius: BorderRadius.circular(3 * s),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .46, 1],
            colors: [Color(0xff1a0126), Color(0xff110119), Color(0xff400752)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 56 * s,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [tab(false), tab(true)],
                    ),
                    Positioned(
                      left: 7 * s,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: _image('ic_nav_back_22', 22 * s),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: (voice ? clips.isEmpty : replies.isEmpty)
                    ? Center(
                        child: Padding(
                          padding: EdgeInsets.only(top: 13 * s),
                          child: _image('bg_empty', 144 * s),
                        ),
                      )
                    : ListView.builder(
                        itemCount: voice ? clips.length : replies.length,
                        itemBuilder: (_, i) => ListTile(
                          title: voice
                              ? _VoiceClip(clips[i].url, clips[i].seconds, s)
                              : Text(replies[i], style: _font(14 * s)),
                          trailing: IconButton(
                            tooltip: '删除',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () {
                              if (voice) {
                                ref.read(_clipsProvider.notifier).remove(i);
                              } else {
                                ref.read(_repliesProvider.notifier).remove(i);
                              }
                            },
                          ),
                        ),
                      ),
              ),
              GestureDetector(
                onTap: add,
                child: Container(
                  alignment: Alignment.center,
                  height: 44 * s,
                  width: 300 * s,
                  decoration: BoxDecoration(
                    color: _pink,
                    borderRadius: BorderRadius.circular(30 * s),
                  ),
                  child: Text(
                    voice ? '添加快捷语音' : '添加快捷文字',
                    style: _font(
                      14 * s,
                      Colors.white,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              SizedBox(height: 7 * s),
              Text(
                '严禁上传任何违反法律法规的内容',
                style: _font(12 * s, const Color(0xffbdbada)),
              ),
              SizedBox(height: 16 * s),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _editText(
  BuildContext context,
  String title,
  String initial, {
  int limit = 60,
}) {
  var draft = initial;
  return showModalBottomSheet<String>(
    barrierColor: Colors.black.withValues(alpha: .6),
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final s = (MediaQuery.sizeOf(ctx).width / 375).clamp(.75, 1.25);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xff1f1635),
            borderRadius: BorderRadius.vertical(top: Radius.circular(10 * s)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16 * s, 0, 16 * s, 16 * s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 53 * s,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Text(
                              '取消',
                              style: _font(15 * s, const Color(0xffc3bed8)),
                            ),
                          ),
                        ),
                        Text(title, style: _font(17 * s)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx, draft.trim()),
                            child: Container(
                              width: 52 * s,
                              height: 28 * s,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _pink,
                                borderRadius: BorderRadius.circular(18 * s),
                              ),
                              child: Text(
                                '确定',
                                style: _font(13 * s, Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 97 * s,
                    padding: EdgeInsets.only(bottom: 10 * s),
                    decoration: BoxDecoration(
                      color: const Color(0xff2b1e46),
                      borderRadius: BorderRadius.circular(10 * s),
                    ),
                    child: TextFormField(
                      initialValue: initial,
                      onChanged: (text) => draft = text,
                      maxLength: limit,
                      style: _font(15 * s),
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      buildCounter:
                          (
                            _, {
                            required currentLength,
                            required isFocused,
                            required maxLength,
                          }) => Text(
                            '$currentLength/$limit字',
                            style: _font(11 * s, Colors.white38),
                          ),
                      decoration: InputDecoration(
                        hintText: '请输入内容',
                        hintStyle: _font(15 * s, Colors.white38),
                        filled: false,
                        contentPadding: EdgeInsets.all(10 * s),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
