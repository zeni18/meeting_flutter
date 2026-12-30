import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../operations/hub.dart' show openCenter;
import 'menu_art.dart';

const _guides = [
  (
    '帮助&教程',
    '快速熟悉规则，尽享畅玩乐趣',
    [
      ('寻找陪伴', '从陪伴页查看技能、试听声音。在个人主页选择服务和时长，确认后即可在我的订单查看进度。'),
      ('成为陪伴师', '在陪伴师中心完成认证、阅读协议并申请。通过后可以认证技能，设置资费和接单状态。'),
      ('账户与消费', '我的钱包中可以查阅金币与钻石明细。可在消费设置中设置单次、单日限额与提醒。'),
    ],
  ),
  (
    '违规管理条例',
    '营造积极健康网络环境，维护平台健康发展',
    [
      ('文明交流', '请尊重他人意愿，禁止辱骂、骚扰、冒充他人或传播他人的个人信息。'),
      ('规范交易', '不得诱导其他用户打赏、刷单、代充或在平台外私下交易。'),
      ('举报与申诉', '可在聊天详情中提交举报。如需对服务订单提出异议，请打开我的订单，在更多操作中发起申诉。'),
    ],
  ),
  (
    '防骗指南',
    '科普典型骗钱套路，避免资金损失',
    [
      ('警惕低价代充', '请勿相信非官方充值、返利或高价回收金币的承诺。不要向陌生人转账。'),
      ('保护账号', '不要向他人发送验证码、支付密码或身份证件。警惕要求共享屏幕或远程操作的陌生人。'),
      ('及时反馈', '发现异常请停止操作，保留相关凭证，通过在线客服反馈。演示工单请只使用虚构信息。'),
    ],
  ),
];

class MineGuides extends StatefulWidget {
  const MineGuides(this.unit, {super.key});
  final double unit;
  @override
  State<MineGuides> createState() => _MineGuidesState();
}

class _MineGuidesState extends State<MineGuides> {
  final controller = PageController(initialPage: 302);
  int selected = 2;
  Timer? timer;
  bool paused = false;
  void schedule() {
    timer?.cancel();
    if (paused || !TickerMode.valuesOf(context).enabled) return;
    timer = Timer(const Duration(seconds: 5), () {
      if (!mounted || !controller.hasClients) return;
      if (ModalRoute.of(context)?.isCurrent == false ||
          controller.position.isScrollingNotifier.value) {
        schedule();
        return;
      }
      controller.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    schedule();
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.unit;
    return SizedBox(
      key: const Key('mine-guides'),
      height: 216 * u,
      child: Material(
        color: minePanel,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(29 * u),
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                onPointerDown: (_) {
                  paused = true;
                  timer?.cancel();
                },
                onPointerUp: (_) {
                  paused = false;
                  schedule();
                },
                onPointerCancel: (_) {
                  paused = false;
                  schedule();
                },
                child: PageView.builder(
                  controller: controller,
                  onPageChanged: (i) {
                    setState(() => selected = i % _guides.length);
                    schedule();
                  },
                  itemBuilder: (ctx, i) {
                    final index = i % _guides.length;
                    final (title, sub, _) = _guides[index];
                    return InkWell(
                      onTap: () =>
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _GuideDetail(index),
                            ),
                          ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: 43 * u,
                            top: 36 * u,
                            child: MineIcon(index, u, guide: true),
                          ),
                          for (final (value, y, h, size, color) in [
                            (title, 41, 54, 46, mineInk),
                            (sub, 108, 41, 35, const Color(0x66ffffff)),
                          ])
                            Positioned(
                              left: 222 * u,
                              top: y * u,
                              width: 723 * u,
                              height: h * u,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    value,
                                    maxLines: 1,
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      fontSize: size * u,
                                      height: 1.16,
                                      letterSpacing: value == sub ? .18 * u : 0,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              right: 35 * u,
              bottom: 17 * u,
              child: IgnorePointer(
                child: Row(
                  children: [
                    for (int i = 0; i < _guides.length; i++)
                      Container(
                        key: ValueKey('guide-dot-$i'),
                        margin: EdgeInsets.only(left: i == 0 ? 0 : 12 * u),
                        width: 17 * u,
                        height: 17 * u,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == selected ? Colors.white : Colors.white30,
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

class _GuideDetail extends StatelessWidget {
  const _GuideDetail(this.index);
  final int index;
  @override
  Widget build(BuildContext context) {
    final (title, sub, items) = _guides[index];
    return Scaffold(
      backgroundColor: const Color(0xff140023),
      appBar: AppBar(title: Text(title), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(sub, style: const TextStyle(color: Colors.white60)),
          for (final (name, text) in items)
            Container(
              margin: const EdgeInsets.only(top: 15),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: minePanel,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 17,
                      color: mineInk,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    text,
                    style: const TextStyle(color: Colors.white70, height: 1.6),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => openCenter(context, '在线客服'),
            child: const Text('在线客服'),
          ),
        ],
      ),
    );
  }
}
