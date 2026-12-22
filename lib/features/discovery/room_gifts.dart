import 'package:material_ui/material_ui.dart';

import '../../shared/widgets.dart';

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
const _catalog = [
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
    this.target,
  });
  final List<int?> seats;
  final int balance;
  final int? target;
  @override
  State<RoomGiftPanel> createState() => _RoomGiftPanelState();
}

class _RoomGiftPanelState extends State<RoomGiftPanel> {
  late int? recipient = widget.target ?? widget.seats.first;
  int tab = 0, count = 1;
  int? selected;
  bool syncWall = true;
  String? error;
  void give() {
    if (selected == null) {
      setState(() => error = '请选择礼物');
      return;
    }
    final (name, price) = _catalog[selected!];
    final cost =
        price *
        count *
        (recipient == null
            ? widget.seats.whereType<int>().where((id) => id != 7).length
            : 1);
    if (cost > widget.balance) {
      setState(() => error = '模拟金币不足');
      return;
    }
    Navigator.pop<RoomGift>(context, (
      recipient: recipient,
      name: name,
      art: selected!,
      syncWall: syncWall,
      count: count,
      cost: cost,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final s = (size.width / 375).clamp(.78, 1.2);
    return Container(
      height: (403 * s + MediaQuery.paddingOf(context).bottom).clamp(
        0.0,
        size.height * .92,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff0a3336), Color(0xff04161b), Color(0xff050e13)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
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
                                alignment: Alignment.center,
                                child: Stack(
                                  alignment: Alignment.topCenter,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(1),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color:
                                            recipient == id || recipient == null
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
                    child: Container(
                      width: 30 * s,
                      height: 30 * s,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _pink),
                        color: recipient == null ? _pink : Colors.transparent,
                      ),
                      child: Text('全麦', style: TextStyle(fontSize: 10 * s)),
                    ),
                  ),
                  SizedBox(width: 14 * s),
                ],
              ),
            ),
            const Divider(height: 1, color: Colors.white10),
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
                            SizedBox(height: 8 * s),
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 13 * s,
                                fontWeight: tab == index
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: tab == index ? _pink : Colors.white54,
                              ),
                            ),
                            SizedBox(height: 5 * s),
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
                  GestureDetector(
                    onTap: () => setState(() => syncWall = !syncWall),
                    child: Row(
                      children: [
                        Icon(
                          syncWall
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 14 * s,
                          color: _pink,
                        ),
                        Text(' 同步到心意墙', style: TextStyle(fontSize: 11 * s)),
                      ],
                    ),
                  ),
                  SizedBox(width: 10 * s),
                ],
              ),
            ),
            Expanded(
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
                              child: FittedBox(child: GiftArt(i, 60 * s)),
                            ),
                            SizedBox(height: 5 * s),
                            Text(
                              _catalog[i].$1,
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
                                  ' ${_catalog[i].$2}',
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
            SizedBox(
              height: 56 * s,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 10 * s),
                child: Row(
                  children: [
                    Image.asset('assets/ui/ic_coin_14.webp', width: 18 * s),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: error ?? ' ${widget.balance}',
                          style: TextStyle(
                            fontSize: 15 * s,
                            fontWeight: FontWeight.bold,
                            color: error == null ? Colors.white : _pink,
                          ),
                          children: [
                            if (error == null)
                              TextSpan(
                                text: '  模拟金币',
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
                                  Text('$count'),
                                  const Icon(Icons.keyboard_arrow_up, size: 16),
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
