import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets.dart';

const highlight = LinearGradient(
  colors: [Color(0xfff731fa), Color(0xff7746ff)],
);
const dim = Color(0xff9585a9);

class DiscoveryFrame extends StatelessWidget {
  const DiscoveryFrame({
    super.key,
    required this.promotion,
    required this.categories,
    required this.body,
    required this.refresh,
  });
  final Widget promotion, categories, body;
  final Future<void> Function() refresh;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      image: DecorationImage(
        image: AssetImage('assets/ui/bg_home_screen.webp'),
        fit: BoxFit.fill,
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          const _Header(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: promotion,
                    ),
                  ),
                  PinnedHeaderSliver(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xff150225), Color(0xff1d0837)],
                        ),
                      ),
                      child: categories,
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverToBoxAdapter(child: body),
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

class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) {
    Widget entry(String title, Widget icon) => GestureDetector(
      onTap: () => notice(context, '$title暂未接入'),
      child: SizedBox(
        width: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            Text(title, style: const TextStyle(fontSize: 9, height: 1.15)),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 10),
      child: SizedBox(
        height: 46,
        child: Row(
          children: [
            Image.asset('assets/ui/ic_title_logo_26.webp', width: 55),
            const Spacer(),
            GestureDetector(
              onTap: () => context.push('/search'),
              child: Container(
                width: MediaQuery.sizeOf(context).width.clamp(300, 440) * .406,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.search, color: dim, size: 18),
                    SizedBox(width: 3),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '用户ID/昵称/房间ID',
                          style: TextStyle(fontSize: 13, color: dim),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            entry(
              '活动',
              const Text('🌟', style: TextStyle(fontSize: 19, height: 1.2)),
            ),
            entry('榜单', Image.asset('assets/ui/ic_rank_home.webp', height: 23)),
          ],
        ),
      ),
    );
  }
}

class CategoryBar extends StatelessWidget {
  const CategoryBar(
    this.labels,
    this.selected,
    this.onSelect,
    this.trailing, {
    super.key,
    this.height = 60,
  });
  final List<String> labels;
  final String selected;
  final ValueChanged<String> onSelect;
  final Widget trailing;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Row(
      children: [
        const SizedBox(width: 6),
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final label in labels)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(label),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: label == selected ? 19 : 14,
                            color: label == selected
                                ? Colors.white
                                : Colors.white70,
                            fontWeight: label == selected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            height: 1.35,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 13,
                          height: 4,
                          decoration: BoxDecoration(
                            color: label == selected
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        trailing,
        const SizedBox(width: 16),
      ],
    ),
  );
}
