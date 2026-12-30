import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/api.dart';
import '../core/network/mock_server.dart' show demoInbox;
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

final unreadProvider = NotifierProvider.autoDispose<Unread, Map<String, int>>(
  Unread.new,
);

extension UnreadCounts on Map<String, int> {
  int get messageTotal => entries.fold(
    0,
    (total, entry) => entry.key == 'square' ? total : total + entry.value,
  );
}

class Unread extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => useMock
      ? {
          'square': 1,
          'system': 40,
          // The seeded photo thread ends in two incoming messages.
          for (final id in demoInbox.keys) id: id == 'u4' ? 2 : 1,
        }
      : {};
  void read(String id) {
    if (state.containsKey(id)) state = {...state}..remove(id);
  }

  void clearMessages() =>
      state = {...state}..removeWhere((id, _) => id != 'square');
}

class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key, this.pink = false});
  final int count;
  final bool pink;
  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final label = count > 99 ? '99+' : '$count';
    // Physical dimensions measured on the 1080px reference, at 2.75 DPR.
    final unit = pink
        ? 1 / 2.75
        : (MediaQuery.sizeOf(context).width / 1080).clamp(.27, .41);
    final width = pink
        ? 25 + 13 * (label.length - 1)
        : 40 + 16 * (label.length - 1);
    return Container(
      width: width * unit,
      height: (pink ? 33 : 34) * unit,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: pink ? const Color(0xffee60f8) : const Color(0xfff74c31),
        borderRadius: BorderRadius.circular(18 * unit),
      ),
      // Center the painted digits. Roboto's "1" leaves more space on the right.
      child: Transform.translate(
        offset: Offset(
          label == '1' ? (pink ? 1 : 1.5) * unit : 0,
          pink ? 0 : unit,
        ),
        child: Text(
          label,
          semanticsLabel: '$count 条未读',
          textAlign: TextAlign.center,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            inherit: false,
            fontFamily: 'BadgeDigits',
            fontSize: (pink ? 23 : 29) * unit,
            color: Colors.white,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
      ),
    );
  }
}

class NavArt extends ConsumerWidget {
  const NavArt(this.asset, this.route, {super.key});
  final String asset, route;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadProvider);
    final count = switch (route) {
      '/square' => unread['square'] ?? 0,
      '/message' => unread.messageTotal,
      _ => 0,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox.square(
          dimension: 28,
          child: Center(
            child: Transform.translate(
              offset: const Offset(0, -1.5 / 2.75),
              child: Image.asset(asset, width: 72 / 2.75, height: 72 / 2.75),
            ),
          ),
        ),
        if (count > 0)
          Positioned(
            left: count > 9 ? 59.5 / 2.75 : 24,
            top: -1.4,
            child: CountBadge(count, key: ValueKey('unread$route'), pink: true),
          ),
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
    this.inbox = false,
  });
  final List<String> labels;
  final int current;
  final ValueChanged<int> select;
  final Widget trailing;
  final bool badge;
  final bool inbox;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: Row(
      children: [
        SizedBox(width: inbox ? 12 : 16),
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
                      padding: EdgeInsets.symmetric(
                        horizontal: inbox ? 9.5 : 7,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            height: 50,
                            child: Align(
                              alignment: inbox
                                  ? const Alignment(0, -.14)
                                  : Alignment.center,
                              widthFactor: 1,
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: i == current
                                      ? 21
                                      : (inbox ? 14.5 : 15),
                                  fontWeight: inbox
                                      ? FontWeight.w600
                                      : FontWeight.bold,
                                  color: inbox
                                      ? (i == current
                                            ? const Color(0xffeae6ff)
                                            : const Color(0xff7b788c))
                                      : (i == current ? Colors.white : dim),
                                ),
                              ),
                            ),
                          ),
                          if (i == current)
                            Positioned(
                              bottom: inbox ? 7 : 6,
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
        SizedBox(width: inbox ? 4 : 14),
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
