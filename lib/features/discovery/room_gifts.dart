import 'package:material_ui/material_ui.dart';

import '../../shared/widgets.dart';
import 'room_art.dart';

class GiftArt extends StatelessWidget {
  const GiftArt(this.index, this.size, {super.key});
  final int index;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipRect(
      child: OverflowBox(
        minWidth: 4 * size,
        maxWidth: 4 * size,
        minHeight: 4 * size,
        maxHeight: 4 * size,
        alignment: Alignment((index % 4 - 1.5) / 1.5, (index ~/ 4 - 1.5) / 1.5),
        child: Image.asset(
          'assets/ui/room_gifts.png',
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

typedef RoomGift = ({
  int? recipient,
  String name,
  int count,
  int cost,
  int art,
  bool syncWall,
});
const giftCatalog = [
  ('圣诞福袋', 52),
  ('麋鹿花环', 66),
  ('温暖小熊', 520),
  ('星愿圣诞树', 99),
  ('糖彩同欢', 199),
  ('平安喵', 520),
  ('圣诞玫瑰塔', 999),
  ('鹿铃圣诞', 1999),
  ('玫瑰', 9),
  ('水晶之心', 88),
  ('皇冠', 188),
  ('紫色花束', 66),
  ('小黄鸭', 6),
  ('钻石', 520),
  ('生日蛋糕', 188),
  ('流星', 66),
];
const broadcastGifts = {6, 7, 8, 10, 11};

RoomGift giftOrder(
  int art,
  int count,
  int? recipient, {
  int people = 1,
  bool syncWall = true,
}) {
  final (name, price) = giftCatalog[art];
  return (
    recipient: recipient,
    name: name,
    art: art,
    syncWall: syncWall,
    count: count,
    cost: price * count * people,
  );
}

const _tabs = ['圣诞节', '经典', '活动', '亲密', '守护'];
const _items = [
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
  [8, 9, 10, 11, 12, 13, 14, 15],
  [12, 4, 14, 5, 15, 7, 2, 1],
  [9, 11, 8, 2, 6, 14],
  [10, 13, 15, 3, 7],
];
const _pink = Color(0xfff13cff);
const _gradient = LinearGradient(colors: [_pink, Color(0xff7847ff)]);

class RoomGiftPanel extends StatefulWidget {
  const RoomGiftPanel({
    super.key,
    required this.seats,
    required this.balance,
    this.recharge,
    this.target,
    this.direct = false,
  });
  final List<int?> seats;
  final int balance;
  final Future<int> Function()? recharge;
  final int? target;
  final bool direct;
  @override
  State<RoomGiftPanel> createState() => _RoomGiftPanelState();
}

class _RoomGiftPanelState extends State<RoomGiftPanel> {
  late int? recipient = widget.target ?? widget.seats.first;
  late int balance = widget.balance;
  int tab = 0, count = 1;
  int? selected;
  bool syncWall = true;
  String? error;
  void give() {
    if (selected == null) {
      setState(() => error = '请选择礼物');
      return;
    }
    final order = giftOrder(
      selected!,
      count,
      recipient,
      syncWall: syncWall,
      people: recipient == null
          ? widget.seats.whereType<int>().where((id) => id != 7).length
          : 1,
    );
    if (order.cost > balance) {
      setState(() => error = '模拟金币不足');
      return;
    }
    Navigator.pop<RoomGift>(context, order);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final s = (size.width / 375).clamp(.78, 1.2);
    return Container(
      height:
          ((widget.direct ? 353 : 403) * s +
                  MediaQuery.paddingOf(context).bottom)
              .clamp(0.0, size.height * .92),
      decoration: BoxDecoration(
        color: widget.direct ? const Color(0xff0b0012) : null,
        gradient: widget.direct
            ? null
            : const LinearGradient(
                colors: [
                  Color(0xff0a3336),
                  Color(0xff04161b),
                  Color(0xff050e13),
                ],
              ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            if (!widget.direct) ...[
              SizedBox(
                height: 50 * s,
                child: Row(
                  children: [
                    SizedBox(width: 16 * s),
                    Text(
                      '送给',
                      style: TextStyle(fontSize: 12 * s, color: Colors.white60),
                    ),
                    SizedBox(width: 10 * s),
                    Expanded(
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final (pos, id) in widget.seats.indexed)
                            if (id != null && id != 7)
                              GestureDetector(
                                onTap: () => setState(() {
                                  recipient = id;
                                  error = null;
                                }),
                                child: Container(
                                  width: 38 * s,
                                  alignment: const Alignment(0, .35),
                                  child: Stack(
                                    alignment: Alignment.topCenter,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(1),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color:
                                              recipient == id ||
                                                  recipient == null
                                              ? _pink
                                              : Colors.transparent,
                                        ),
                                        child: Portrait(id, 28 * s),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.only(top: 25 * s),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            pos == 0 ? '房主' : '$pos麦',
                                            style: TextStyle(
                                              color: Colors.black,
                                              fontSize: 8 * s,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() {
                        recipient = null;
                        error = null;
                      }),
                      child: CustomPaint(
                        painter: _AllSeatsRing(recipient == null),
                        child: SizedBox.square(
                          dimension: 30 * s,
                          child: Center(
                            child: Text(
                              '全麦',
                              style: TextStyle(fontSize: 10 * s),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 14 * s),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white10),
            ],
            SizedBox(
              height: 47 * s,
              child: Row(
                children: [
                  SizedBox(width: 6 * s),
                  for (final (index, name) in _tabs.indexed)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          tab = index;
                          selected = null;
                          error = null;
                        }),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(height: 5 * s),
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: tab == index ? 14 * s : 13 * s,
                                fontWeight: tab == index
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: tab == index ? _pink : Colors.white54,
                              ),
                            ),
                            SizedBox(height: 7 * s),
                            Container(
                              height: 3,
                              width: 12,
                              decoration: BoxDecoration(
                                color: tab == index
                                    ? _pink
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!widget.direct)
                    GestureDetector(
                      onTap: () => setState(() => syncWall = !syncWall),
                      child: Row(
                        children: [
                          Container(
                            width: 12 * s,
                            height: 12 * s,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: syncWall ? _gradient : null,
                              border: syncWall
                                  ? null
                                  : Border.all(color: Colors.white54),
                            ),
                            child: syncWall
                                ? Icon(
                                    Icons.check,
                                    size: 9 * s,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                          Text(' 同步到心意墙', style: TextStyle(fontSize: 12 * s)),
                        ],
                      ),
                    ),
                  SizedBox(width: 10 * s),
                ],
              ),
            ),
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, .90, 1],
                ).createShader(rect),
                child: GridView.count(
                  key: ValueKey(tab),
                  padding: EdgeInsets.zero,
                  crossAxisCount: 4,
                  childAspectRatio: .93,
                  children: [
                    for (final i in _items[tab])
                      GestureDetector(
                        key: Key('gift-$i'),
                        onTap: () => setState(() {
                          selected = i;
                          error = null;
                        }),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: selected == i ? _pink : Colors.transparent,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            color: selected == i ? Colors.white10 : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  child: _GiftTileArt(
                                    i,
                                    seasonal: tab == 0,
                                    direct: widget.direct,
                                  ),
                                ),
                              ),
                              SizedBox(height: 5 * s),
                              Text(
                                giftCatalog[i].$1,
                                style: TextStyle(
                                  fontSize: 10 * s,
                                  color: Colors.white,
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Image.asset(
                                    'assets/ui/ic_coin_14.webp',
                                    width: 10 * s,
                                  ),
                                  Text(
                                    ' ${giftCatalog[i].$2}',
                                    style: TextStyle(fontSize: 9 * s),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 56 * s,
              child: Padding(
                padding: EdgeInsets.fromLTRB(10 * s, 0, 10 * s, 8 * s),
                child: Row(
                  children: [
                    Image.asset('assets/ui/ic_coin_common.webp', width: 18 * s),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.recharge == null
                            ? null
                            : () async {
                                final next = await widget.recharge!();
                                if (mounted) {
                                  setState(() {
                                    balance = next;
                                    error = null;
                                  });
                                }
                              },
                        child: Text.rich(
                          TextSpan(
                            text: error ?? ' $balance',
                            style: TextStyle(
                              fontSize: 15 * s,
                              fontWeight: FontWeight.bold,
                              color: error == null ? Colors.white : _pink,
                            ),
                            children: [
                              if (widget.recharge != null)
                                TextSpan(
                                  text: '  充值 ›',
                                  style: TextStyle(
                                    color: _pink,
                                    fontWeight: FontWeight.normal,
                                    fontSize: 13 * s,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      height: 34 * s,
                      decoration: BoxDecoration(
                        border: Border.all(color: _pink),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        children: [
                          PopupMenuButton<int>(
                            onSelected: (v) => setState(() {
                              count = v;
                              error = null;
                            }),
                            itemBuilder: (_) => [
                              for (final n in [1, 10, 66, 99, 520])
                                PopupMenuItem(value: n, child: Text('$n')),
                            ],
                            child: SizedBox(
                              width: 68 * s,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Spacer(),
                                  Text('$count'),
                                  const Spacer(),
                                  const Icon(Icons.keyboard_arrow_up, size: 16),
                                  const SizedBox(width: 4),
                                ],
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: give,
                            child: Container(
                              width: 70 * s,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                gradient: _gradient,
                                borderRadius: BorderRadius.horizontal(
                                  right: Radius.circular(30),
                                ),
                              ),
                              child: Text(
                                '赠送',
                                style: TextStyle(
                                  fontSize: 14 * s,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftTileArt extends StatelessWidget {
  const _GiftTileArt(this.id, {required this.seasonal, required this.direct});
  final int id;
  final bool seasonal, direct;
  @override
  Widget build(BuildContext context) {
    final marker = switch (id) {
      0 => '福袋',
      1 => '',
      _ when !direct && broadcastGifts.contains(id) => '全 特',
      _ => '特',
    };
    final ribbon = switch (id) {
      1 || 2 => '限时活动',
      3 || 4 || 5 => '圣诞节',
      _ => '',
    };
    return SizedBox(
      width: 82,
      height: 58,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          CustomPaint(
            foregroundPainter: const Glints(),
            child: GiftArt(id, 55),
          ),
          if ((seasonal || (!direct && broadcastGifts.contains(id))) &&
              marker.isNotEmpty)
            Positioned(
              right: 2,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: Colors.white10,
                ),
                child: Text(
                  marker,
                  style: const TextStyle(
                    fontSize: 8,
                    height: 1.2,
                    color: Color(0xffec62ff),
                  ),
                ),
              ),
            ),
          if (seasonal && ribbon.isNotEmpty)
            Positioned(
              left: 11,
              bottom: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: id < 3
                      ? const Color(0xff44ac22)
                      : const Color(0xffff3000),
                  borderRadius: BorderRadius.circular(1),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                child: Text(
                  ribbon,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 5,
                    height: 1,
                    letterSpacing: 0,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AllSeatsRing extends CustomPainter {
  const _AllSeatsRing(this.selected);
  final bool selected;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = _pink;
    if (selected) {
      canvas.drawOval(Offset.zero & size, pen);
      return;
    }
    pen
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75;
    const step = 6.283185307179586 / 30;
    for (int i = 0; i < 30; i++) {
      canvas.drawArc(Offset.zero & size, step * i, step * .52, false, pen);
    }
  }

  @override
  bool shouldRepaint(_AllSeatsRing old) => old.selected != selected;
}
