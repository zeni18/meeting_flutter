import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/api.dart';
import '../features/discovery/frame.dart' show highlight, dim;

const demoPostExtras = {
  'p0': ('随语', 16),
  'p1': ('声音交友', 6),
  'p4': ('名人堂', 10),
  'p2': ('晒晒我的花园', 14),
  'p5': ('随语', 9),
};
final momentLikesProvider =
    NotifierProvider.autoDispose<MomentLikes, Set<String>>(MomentLikes.new);

class MomentLikes extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};
  void toggle(String id) {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  }
}

final followsProvider = NotifierProvider.autoDispose<DemoFollows, Set<String>>(
  DemoFollows.new,
);

class DemoFollows extends Notifier<Set<String>> {
  @override
  Set<String> build() => useMock ? {'u2', 'u3'} : {};
  void toggle(String id) {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  }
}

final unreadProvider = NotifierProvider.autoDispose<Unread, Set<String>>(
  Unread.new,
);

class Unread extends Notifier<Set<String>> {
  @override
  Set<String> build() =>
      useMock ? {'square', 'system', 'u1', 'u2', 'u3', 'u4', 'u5', 'u6'} : {};
  void read(String id) {
    if (state.contains(id)) state = {...state}..remove(id);
  }

  void clearMessages() => state = state.where((id) => id == 'square').toSet();
}

class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.pink = false});
  final int count;
  final bool pink;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 13, minHeight: 13),
    padding: const EdgeInsets.symmetric(horizontal: 3),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: pink ? const Color(0xffe842ce) : const Color(0xffff4b27),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '$count',
      style: const TextStyle(fontSize: 10, color: Colors.white, height: 1.1),
    ),
  );
}

class NavArt extends ConsumerWidget {
  const NavArt(this.asset, this.route, {super.key});
  final String asset, route;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadProvider);
    final count = switch (route) {
      '/square' => unread.contains('square') ? 1 : 0,
      '/message' => unread.where((i) => i != 'square').length,
      _ => 0,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Image.asset(asset, width: 28, height: 28),
        if (count > 0)
          Positioned(left: 23, top: -1, child: CountBadge(count, pink: true)),
      ],
    );
  }
}

class SocialBackground extends StatelessWidget {
  const SocialBackground({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      image: DecorationImage(
        image: AssetImage('assets/ui/bg_home_screen.webp'),
        fit: BoxFit.fill,
      ),
    ),
    child: SafeArea(bottom: false, child: child),
  );
}

class SocialTabs extends StatelessWidget {
  const SocialTabs(
    this.labels,
    this.current,
    this.select,
    this.trailing, {
    super.key,
    this.badge = false,
  });
  final List<String> labels;
  final int current;
  final ValueChanged<int> select;
  final Widget trailing;
  final bool badge;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: Row(
      children: [
        const SizedBox(width: 16),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, label) in labels.indexed)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => select(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            height: 50,
                            child: Center(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: i == current ? 21 : 15,
                                  fontWeight: FontWeight.bold,
                                  color: i == current ? Colors.white : dim,
                                ),
                              ),
                            ),
                          ),
                          if (i == current)
                            Positioned(
                              bottom: 6,
                              child: Container(
                                width: 16,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          if (badge && i == 0)
                            const Positioned(
                              top: 10,
                              right: -3,
                              child: CircleAvatar(
                                radius: 3,
                                backgroundColor: Color(0xffff4a95),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        trailing,
        const SizedBox(width: 14),
      ],
    ),
  );
}

class SocialAction extends StatelessWidget {
  const SocialAction(this.label, this.action, {super.key, this.icon});
  final String label;
  final VoidCallback action;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: action,
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        gradient: highlight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 15), const SizedBox(width: 3)],
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
        ],
      ),
    ),
  );
}
