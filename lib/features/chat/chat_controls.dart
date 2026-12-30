part of 'chat.dart';

class _ChatWarmth extends StatelessWidget {
  const _ChatWarmth(this.s, this.count);
  final double s;
  final int count;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xaaffefff), Color(0x30ffffff), Color(0xdcaf93fd)],
        ).createShader(bounds),
        child: Icon(
          Icons.favorite_border_rounded,
          color: Colors.white,
          size: 27 * s,
        ),
      ),
      Container(
        padding: EdgeInsets.symmetric(horizontal: 3 * s),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xffff47b4), Color(0xfffd76ce)],
          ),
          borderRadius: BorderRadius.circular(8 * s),
        ),
        child: Text(
          '${(count / 100).toStringAsFixed(2)}℃',
          style: _font(
            9 * s,
            Colors.white,
          ).copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    ],
  );
}

class _ProfileIntro extends StatelessWidget {
  const _ProfileIntro(this.p, this.s);
  final Profile p;
  final double s;

  @override
  Widget build(BuildContext context) {
    final tags = [
      p.gender == '女生' ? '女' : '男',
      '${p.age}岁',
      if (useMock)
        const ['双子座', '狮子座', '天秤座', '双鱼座', '巨蟹座', '白羊座', '射手座'][p.avatar - 1],
      if (p.tone.isNotEmpty) p.tone,
      if (p.city.isNotEmpty) useMock ? 'IP属地：${p.city}' : p.city,
      if (useMock && p.id == 'u2') ...[
        '治愈声线',
        '一起听歌',
      ] else if (useMock && p.id == 'u3') ...[
        '知性温柔',
        '闲聊扩列',
      ] else
        ...p.tags,
      ...p.skills,
      if (useMock && p.id == 'u2') '声音交友',
      if (useMock && p.id == 'u3') '游戏开黑',
    ];
    Widget line(Widget icon, Widget content) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        icon,
        SizedBox(width: 8 * s),
        Expanded(child: content),
      ],
    );
    return Container(
      key: const Key('chat-intro'),
      margin: EdgeInsets.fromLTRB(16 * s, 4 * s, 16 * s, 0),
      padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 12 * s),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff411b4d), Color(0xff302252)],
        ),
        borderRadius: BorderRadius.circular(10 * s),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          line(
            _image('ic_msg_user_card_tags', 16 * s),
            Wrap(
              spacing: 5 * s,
              runSpacing: 8 * s,
              children: [
                for (final tag in tags)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 6 * s,
                      vertical: 2.25 * s,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x23ffffff),
                      borderRadius: BorderRadius.circular(14 * s),
                    ),
                    child: Text(tag, style: _font(11 * s)),
                  ),
              ],
            ),
          ),
          if (p.voiceUrl.isNotEmpty) ...[
            SizedBox(height: 24 * s),
            line(
              _image('ic_msg_user_card_audio', 16 * s),
              Align(
                alignment: Alignment.centerLeft,
                child: VoiceButton(p, chatScale: s),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions(this.s, this.send, {this.incoming});
  final String? incoming;
  List<String> get choices {
    if (incoming == null) return ['美女来聊聊', '小姐姐聊会'];
    if (incoming!.contains('八点见')) return ['好呀，八点见！', '期待你的新版本！'];
    if (incoming!.startsWith('早')) return ['早呀，小可爱！', '早上好呀，朋友！'];
    return ['你好呀，最近在忙什么？', '有空一起聊会吗？'];
  }

  final double s;
  final ValueChanged<String> send;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 29 * s),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 17 * s,
          child: Row(
            children: [
              CustomPaint(size: Size(17 * s, 16 * s), painter: const _AiIcon()),
              SizedBox(width: 5 * s),
              Text(
                incoming == null ? '灵感聊天推荐' : '灵感回复推荐',
                style: _font(13 * s, const Color(0xffbdbada)),
              ),
            ],
          ),
        ),
        for (final text in choices) ...[
          SizedBox(height: 12 * s),
          GestureDetector(
            onTap: () => send(text),
            child: Container(
              height: 40 * s,
              padding: EdgeInsets.symmetric(horizontal: 10 * s),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10 * s),
                gradient: const LinearGradient(
                  colors: [Color(0xff281c50), Color(0xff321538)],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(text, style: _font(13 * s)),
                  _image('ic_recommend_reply_send', 24 * s),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.onCall,
    required this.pickPhoto,
    required this.onRecord,
    required this.s,
    required this.input,
    required this.focus,
    required this.busy,
    required this.voice,
    required this.faces,
    required this.showTools,
    required this.onSend,
    required this.switchMode,
    required this.onGift,
    required this.onFocus,
  });
  final double s;
  final TextEditingController input;
  final FocusNode focus;
  final bool busy, voice, faces, showTools;
  final VoidCallback onSend, onFocus;
  final VoidCallback? onGift;
  final VoidCallback? onCall;
  final ValueChanged<bool> pickPhoto;
  final void Function(String, int) onRecord;
  final void Function({required bool audio}) switchMode;

  Widget _editor() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        focus.requestFocus();
        onFocus();
      },
      child: Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: TextField(
          focusNode: focus,
          controller: input,
          onTap: onFocus,
          maxLength: 500,
          maxLines: null,
          style: _font(14 * s),
          cursorWidth: s,
          cursorColor: _pink,
          textAlignVertical: TextAlignVertical.center,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => onSend(),
          decoration: InputDecoration(
            isCollapsed: true,
            filled: false,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 10 * s,
              vertical: 4 * s,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            counterText: '',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget action(String id, String label, VoidCallback? tap) => Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        key: Key('chat-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: SizedBox(
          width: 40 * s,
          height: 40 * s,
          child: Center(child: _image('ic_im_btn_$id', 25 * s)),
        ),
      ),
    );
    return ColoredBox(
      color: const Color(0xff1f1635),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(13.5 * s, 8.5 * s, 16 * s, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                action(
                  voice ? 'keyboard' : 'voice',
                  voice ? '键盘' : '语音',
                  () => switchMode(audio: true),
                ),
                SizedBox(width: 4.5 * s),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 4 * s),
                    child: Container(
                      key: const Key('chat-input-pill'),
                      constraints: BoxConstraints(
                        minHeight: 32 * s,
                        maxHeight: (voice ? 32 : 80) * s,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1aeeeeee),
                        borderRadius: BorderRadius.circular(16 * s),
                      ),
                      child: voice
                          ? _HoldToRecord(s, onRecord, enabled: !busy)
                          : _editor(),
                    ),
                  ),
                ),
                SizedBox(width: 8 * s),
                ValueListenableBuilder(
                  valueListenable: input,
                  builder: (_, value, child) {
                    final enabled =
                        !busy && value.text.trim().isNotEmpty && !voice;
                    return Semantics(
                      button: true,
                      enabled: enabled,
                      label: '发送',
                      child: GestureDetector(
                        key: const Key('chat-send'),
                        onTap: enabled ? onSend : null,
                        child: SizedBox(
                          width: 64 * s,
                          height: 40 * s,
                          child: Center(
                            child: Image.asset(
                              'assets/ui/ic_im_btn_send_${enabled ? 'normal' : 'disable'}.webp',
                              width: 64 * s,
                              height: 37 * s,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          if (showTools)
            Padding(
              padding: EdgeInsets.fromLTRB(13.5 * s, 2 * s, 23.5 * s, 4 * s),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  action('photo', '照片', () => pickPhoto(false)),
                  action('camera', '相机', () => pickPhoto(true)),
                  action('call', '通话', onCall),
                  action('gift', '礼物', onGift),
                  action(
                    faces ? 'keyboard' : 'face',
                    faces ? '键盘' : '表情',
                    () => switchMode(audio: false),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

const _faces = <String, int>{
  '😁': 141,
  '😜': 113,
  '😓': 75,
  '🤭': 7,
  '🫢': 9,
  '🤯': 69,
  '🤔': 61,
  '🐷': 85,
  '🌹': 88,
  '😭': 76,
  '😂': 33,
  '🤫': 27,
  '🕶️': 120,
  '🤗': 59,
  '😤': 37,
  '💩': 5,
  '💣': 79,
  '🔪': 107,
  '😊': 18,
  '😍': 105,
  '🥰': 38,
  '😎': 48,
  '🥺': 22,
  '🙂': 49,
  '😡': 53,
  '😴': 39,
  '😱': 54,
  '😰': 10,
  '❤️': 83,
  '💋': 95,
  '🙄': 91,
  '🧐': 8,
  '🥹': 17,
  '😳': 23,
  '😚': 3,
  '🥲': 51,
  '😒': 67,
  '😮': 90,
  '💤': 93,
  '🤐': 124,
  '👍': 45,
  '🤟': 82,
  '✌️': 104,
  '🤝': 66,
  '☝️': 43,
  '🤲': 63,
  '🤙': 14,
  '👊': 64,
  '⚽': 92,
  '🏀': 98,
  '🏓': 4,
  '♟️': 114,
  '🎤': 138,
  '🀄': 139,
  '🍭': 72,
  '🎉': 46,
  '😻': 86,
  '🐧': 94,
  '💞': 84,
  '🐼': 80,
  '🐸': 129,
  '🐥': 87,
  '🙇': 52,
  '🙌': 60,
  '🎁': 97,
  '💍': 122,
  '🎂': 108,
  '☕': 25,
  '🍉': 112,
  '😏': 119,
  '🌙': 71,
  '☀️': 34,
};

Widget _face(int id, double size) =>
    Image.asset('assets/ui/emoji_$id.png', width: size, height: size);

class _MessageBody extends StatelessWidget {
  const _MessageBody(this.text, this.s);
  final String text;
  final double s;
  @override
  Widget build(BuildContext context) {
    final style = _font(14 * s, Colors.white).copyWith(height: 1.4);
    final spans = <InlineSpan>[];
    var start = 0, offset = 0;
    for (final ch in text.characters) {
      final id = _faces[ch];
      if (id != null) {
        if (start < offset) {
          spans.add(TextSpan(text: text.substring(start, offset)));
        }
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _face(id, 21 * s),
          ),
        );
        start = offset + ch.length;
      }
      offset += ch.length;
    }
    if (spans.isEmpty) return Text(text, style: style);
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      semanticsLabel: text,
    );
  }
}

class _EmojiBoard extends StatefulWidget {
  const _EmojiBoard(this.input, this.s);
  final TextEditingController input;
  final double s;
  @override
  State<_EmojiBoard> createState() => _EmojiBoardState();
}

class _EmojiBoardState extends State<_EmojiBoard> {
  int page = 0;
  void insert(String value) {
    final input = widget.input, selection = input.selection;
    final text = input.text;
    var start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    if (value.isEmpty && start == end && start > 0) {
      start -= text.substring(0, start).characters.last.length;
    }
    final updated = text.replaceRange(start, end, value);
    if (updated.characters.length > 500) return;
    input.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final all = _faces.entries.toList();
    const starts = [0, 40, 48, 56, 64, 72];
    final items = all.sublist(starts[page], starts[page + 1]);
    return ColoredBox(
      color: const Color(0xff0b0022),
      child: Column(
        children: [
          Expanded(
            child: GridView.builder(
              key: ValueKey(page),
              padding: EdgeInsets.zero,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisExtent: 44 * s,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                key: Key('face-$i'),
                onTap: () => insert(items[i].key),
                child: Center(child: _face(items[i].value, 28 * s)),
              ),
            ),
          ),
          ColoredBox(
            color: const Color(0xff230b32),
            child: SizedBox(
              height: 49 * s,
              child: Row(
                children: [
                  for (int i = 0; i < 5; i++)
                    GestureDetector(
                      onTap: () => setState(() => page = i),
                      child: Container(
                        alignment: Alignment.center,
                        margin: EdgeInsets.symmetric(horizontal: 5 * s),
                        width: 35 * s,
                        height: 35 * s,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6 * s),
                          color: page == i ? const Color(0xff492266) : null,
                        ),
                        child: i == 0
                            ? _image('biz_chat_ic_emoji_default', 23 * s)
                            : _face(all[starts[i]].value, 22 * s),
                      ),
                    ),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    key: const Key('chat-delete'),
                    onTap: () => insert(''),
                    child: SizedBox(
                      width: 45 * s,
                      height: 45 * s,
                      child: Center(
                        child: _image('biz_chat_ic_delete_face', 20 * s),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiIcon extends CustomPainter {
  const _AiIcon();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 17, size.height / 16);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xfff04ae0), Color(0xff7322c9)],
      ).createShader(const Rect.fromLTWH(0, 0, 17, 16));
    canvas.drawPath(
      Path()
        ..moveTo(0, 16)
        ..lineTo(5.5, 0)
        ..lineTo(9, 0)
        ..lineTo(14, 13)
        ..lineTo(14, 6)
        ..lineTo(17, 6)
        ..lineTo(17, 16)
        ..lineTo(11.5, 16)
        ..lineTo(7.2, 4)
        ..lineTo(4.4, 12)
        ..lineTo(8, 12)
        ..lineTo(8, 16)
        ..close(),
      paint,
    );
    canvas.drawCircle(const Offset(15, 2), 2, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AiIcon oldDelegate) => false;
}
