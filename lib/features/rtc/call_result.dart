part of 'order_call.dart';

class _CallResult extends ConsumerStatefulWidget {
  const _CallResult(this.call);
  final _Conversation call;
  @override
  ConsumerState<_CallResult> createState() => _ResultState();
}

class _ResultState extends ConsumerState<_CallResult> {
  int score = 5;
  static const comments = ['非常不满意', '不满意', '一般', '满意', '非常满意'];
  @override
  Widget build(BuildContext context) {
    const muted = Color(0xffafabc3);
    const gold = Color(0xffffd476);
    final call = widget.call;
    final selfAvatar = ref.read(sessionProvider).user?.avatar ?? 7;
    Widget number(String name, String value) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: const TextStyle(color: gold, fontSize: 15)),
        const SizedBox(height: 9.5),
        Text(name, style: const TextStyle(color: muted, fontSize: 12)),
      ],
    );
    return SingleChildScrollView(
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 75),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
              child: ColoredBox(
                color: const Color(0xff2d1a37),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: AspectRatio(
                        aspectRatio: 375 / 245,
                        child: Image.asset(
                          'assets/ui/bg_calling_result.webp',
                          fit: BoxFit.fill,
                        ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 58),
                          const Text(
                            '通话已结束',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 17),
                          ),
                          const SizedBox(height: 21),
                          SizedBox(
                            height: 50,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: number('通话时长', call.duration),
                                  ),
                                ),
                                const SizedBox(width: 27),
                                const VerticalDivider(
                                  width: 1,
                                  thickness: .5,
                                  color: Color(0xff7b788c),
                                ),
                                SizedBox(
                                  width:
                                      MediaQuery.sizeOf(context).width * .2684,
                                  child: Center(child: number('陪伴值', '0')),
                                ),
                                const VerticalDivider(
                                  width: 1,
                                  thickness: .5,
                                  color: Color(0xff7b788c),
                                ),
                                const SizedBox(width: 27),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: number('支出金币', '—'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 28.5, 16, 13),
                            child: Text(
                              '给个评价吧',
                              style: TextStyle(fontSize: 13, color: muted),
                            ),
                          ),
                          Row(
                            children: [
                              const SizedBox(width: 15),
                              for (int i = 1; i <= 5; i++)
                                _button(
                                  '$i 星',
                                  () => setState(() => score = i),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Image.asset(
                                      'assets/ui/ic_score_star_${i <= score ? 'yellow' : 'grey'}.webp',
                                      width: 20,
                                      height: 20,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 9),
                              Text(
                                comments[score - 1],
                                style: const TextStyle(
                                  color: Color(0xfffed275),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Center(
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xffff78ed),
                                backgroundColor: Colors.white10,
                                minimumSize: const Size(185, 38),
                              ),
                              onPressed: () {
                                ref.read(ledgerProvider.notifier).setValues({
                                  '通话评价${call.voice.id}': comments[score - 1],
                                });
                                Navigator.pop(context);
                                notice(context, '本次通话评价已保存在本机');
                              },
                              child: const Text(
                                '提交',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 19.5),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 300,
              height: 150,
              child: Stack(
                children: [
                  for (final isCaller in [true, false])
                    Positioned(
                      left: isCaller ? 70 : 130,
                      top: 25,
                      child: Portrait(
                        isCaller == call.incoming ? 2 : selfAvatar,
                        100,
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
