part of 'chat.dart';

typedef _Note = ({String name, String description, String? image});
final _notes = NotifierProvider<_Notes, Map<String, _Note>>(_Notes.new);

class _Notes extends Notifier<Map<String, _Note>> {
  @override
  Map<String, _Note> build() => {};
  void save(String id, _Note note) => state = {...state, id: note};
}

class _PhotoSlot extends ConsumerWidget {
  const _PhotoSlot(this.url, this.changed, {this.evidence = false});
  final String? url;
  final ValueChanged<String?> changed;
  final bool evidence;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = _scale(context);
    final size = (evidence ? 100 : 105) * s;
    return GestureDetector(
      onTap: () async {
        if (url != null) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => _PhotoViewer(url!)),
          );
          return;
        }
        try {
          final path = await ref.read(mediaDeviceProvider).pick(false);
          if (context.mounted && path != null) changed(path);
        } catch (_) {
          if (context.mounted) notice(context, '未能读取照片');
        }
      },
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular((evidence ? 5 : 10) * s),
          border: Border.all(color: _pink),
        ),
        child: url == null
            ? Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(width: 28 * s, height: 1, color: _pink),
                    Container(width: 1, height: 28 * s, color: _pink),
                  ],
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image(
                    image: _photoSource(url!),
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) =>
                        const Icon(Icons.broken_image),
                  ),
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      tooltip: '移除照片',
                      icon: const Icon(Icons.cancel),
                      onPressed: () => changed(null),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

Widget _entry(
  double s,
  String hint,
  String initial,
  ValueChanged<String> changed, {
  required double height,
  int limit = 200,
  bool report = false,
}) => Container(
  height: height * s,
  alignment: height > 60 ? Alignment.topLeft : Alignment.centerLeft,
  padding: EdgeInsets.all(12 * s),
  decoration: BoxDecoration(
    color: report ? _panelBg : const Color(0xff2b1a36),
    borderRadius: BorderRadius.circular(10 * s),
  ),
  child: TextFormField(
    initialValue: initial,
    onChanged: changed,
    maxLines: height > 60 ? null : 1,
    textAlignVertical: height > 60
        ? TextAlignVertical.top
        : TextAlignVertical.center,
    cursorColor: _pink,
    cursorWidth: s,
    maxLength: limit,
    style: _font(15 * s),
    decoration:
        InputDecoration.collapsed(
          hintText: hint,
          hintStyle: _font(14 * s, Colors.white38),
        ).copyWith(
          counterText: '',
          filled: false,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
  ),
);

class _NotePage extends ConsumerStatefulWidget {
  const _NotePage(this.peer);
  final Profile peer;
  @override
  ConsumerState<_NotePage> createState() => _NoteState();
}

class _NoteState extends ConsumerState<_NotePage> {
  late String name, description;
  String? image;
  @override
  void initState() {
    super.initState();
    final old = ref.read(_notes)[widget.peer.id];
    name = old?.name ?? '';
    description = old?.description ?? '';
    image = old?.image;
  }

  @override
  Widget build(BuildContext context) {
    final s = _scale(context);
    Widget label(String text) => Padding(
      padding: EdgeInsets.only(top: 16 * s, bottom: 9 * s),
      child: Text(text, style: _font(15 * s)),
    );
    return Scaffold(
      backgroundColor: _chatBg,
      appBar: _appBar(
        context,
        '设置备注',
        color: _chatBg,
        action: GestureDetector(
          onTap: () {
            ref.read(_notes.notifier).save(widget.peer.id, (
              name: name.trim(),
              description: description.trim(),
              image: image,
            ));
            Navigator.pop(context);
          },
          child: Container(
            width: 48 * s,
            height: 24 * s,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: _buttonGradient,
              borderRadius: BorderRadius.circular(20 * s),
            ),
            child: Text('确认', style: _font(12 * s, Colors.white)),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16 * s, 7 * s, 16 * s, 24 * s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('昵称：${widget.peer.name}', style: _font(15 * s)),
            label('备注'),
            _entry(s, '添加备注名', name, (v) => name = v, height: 52, limit: 20),
            label('描述'),
            _entry(s, '添加描述', description, (v) => description = v, height: 110),
            label('照片'),
            _PhotoSlot(image, (v) => setState(() => image = v)),
          ],
        ),
      ),
    );
  }
}

class _ReportPage extends StatefulWidget {
  const _ReportPage();
  @override
  State<_ReportPage> createState() => _ReportState();
}

class _ReportState extends State<_ReportPage> {
  String? reason, photo;
  String draft = '';
  @override
  Widget build(BuildContext context) {
    final s = _scale(context);
    final style = _font(14 * s, Colors.white60);
    const reasons = [
      '引导第三方',
      '低俗色情',
      '人身攻击',
      '网络暴力',
      '未成年用户',
      '垃圾广告',
      '网络诈骗',
      '礼物套现',
      '欺诈消费',
      '侵犯版权',
      '侵犯隐私',
      '封建恐怖',
      '敏感涉政',
      '暴力血腥',
      '恐怖分子',
      '违法违禁',
      '其他违规',
    ];
    return Scaffold(
      backgroundColor: _sheetBg,
      appBar: _appBar(
        context,
        '举报',
        color: _sheetBg,
        action: TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: _appBar(context, '举报须知'),
                backgroundColor: Colors.white,
                body: ListView(
                  padding: EdgeInsets.fromLTRB(21 * s, 14 * s, 21 * s, 24 * s),
                  children: [
                    for (final line in const [
                      '1、请您根据举报的规则，在软件受理举报的范围内进行举报；',
                      '2、请您自觉遵守中华人民共和国宪法和法律；',
                      '3、您应对举报内容的真实性、客观性负责，不得捏造事实、制造假证、诬告陷害他人；',
                      '4、举报后，官方会进行核实并严肃处理，请不要重复举报。',
                    ])
                      Padding(
                        padding: EdgeInsets.only(bottom: 12 * s),
                        child: Text(
                          line,
                          style: _font(
                            13 * s,
                            const Color(0xff666666),
                          ).copyWith(height: 1.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          child: Text('举报须知', style: _font(13 * s, Colors.white60)),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16 * s, 19 * s, 16 * s, 24 * s),
        children: [
          Text('类型', style: style),
          SizedBox(height: 8 * s),
          for (int i = 0; i < reasons.length; i += 3)
            Padding(
              padding: EdgeInsets.only(bottom: 10 * s),
              child: Wrap(
                spacing: 14 * s,
                runSpacing: 5 * s,
                children: [
                  for (final text in reasons.skip(i).take(3))
                    GestureDetector(
                      onTap: () => setState(() => reason = text),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 11 * s,
                          vertical: 4.5 * s,
                        ),
                        decoration: BoxDecoration(
                          color: reason == text
                              ? const Color(0xff5d2369)
                              : const Color(0xff242138),
                          borderRadius: BorderRadius.circular(20 * s),
                        ),
                        child: Text(
                          text,
                          style: _font(
                            14 * s,
                            reason == text ? _pink : Colors.white38,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          SizedBox(height: 10 * s),
          Text('请上传图片证据', style: style),
          SizedBox(height: 12 * s),
          Align(
            alignment: Alignment.centerLeft,
            child: _PhotoSlot(
              photo,
              (v) => setState(() => photo = v),
              evidence: true,
            ),
          ),
          SizedBox(height: 20 * s),
          Text('请详细描述举报内容', style: style),
          SizedBox(height: 12 * s),
          _entry(
            s,
            '越详细处理速度越快，不少于10个字',
            draft,
            (v) => draft = v,
            height: 96,
            report: true,
            limit: 500,
          ),
          SizedBox(height: 20 * s),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _pink,
              minimumSize: Size(0, 44 * s),
            ),
            onPressed: () async {
              if (reason == null) {
                notice(context, '请选择举报类型');
                return;
              }
              if (draft.trim().characters.length < 10) {
                notice(context, '请填写至少10个字的描述');
                return;
              }
              final done = await _confirm(
                context,
                '本地举报演示',
                '仅向本地模拟后台发送举报类别和示例描述，不发送图片。请勿填写真实个人信息。',
                action: '提交演示举报',
              );
              if (done && context.mounted) {
                if (useMock) {
                  ProviderScope.containerOf(context, listen: false)
                      .read(ledgerProvider.notifier)
                      .add(
                        'report',
                        reason!,
                        draft.trim().characters.take(160).toString(),
                        status: '待处理',
                      );
                }
                Navigator.pop(context);
              }
            },
            child: Text('提交', style: _font(17 * s, Colors.white)),
          ),
        ],
      ),
    );
  }
}
