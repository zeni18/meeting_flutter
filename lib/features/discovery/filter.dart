import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart' show phoneOverlay;
import '../../shared/models.dart';
import 'frame.dart';

const filterGroups = {
  '身份': ['消费用户', '陪伴师'],
  '性别': ['男生', '女生'],
  '年龄': ['全部', '18-25岁', '26-30岁', '31-35岁', '36-40岁', '40岁以上'],
  '技能': [
    '全部',
    '王者荣耀',
    '和平精英',
    '金铲铲之战',
    'LOL手游',
    '虚拟恋人',
    '私密树洞',
    '休闲游戏',
    '睡前晚安',
    '情感疗愈',
    '失恋陪伴',
    '闲聊扩列',
    '全能点唱',
  ],
  '价格': ['全部', '30币以下', '30-60币', '60币以上'],
  '音色': ['全部', '萝莉音', '少女音', '少御音', '温御音', '御姐音', '御妈音', '少妈音'],
};
const initialFilter = {'身份': '陪伴师', '性别': '女生'};

bool matchesProfile(Profile p, String tab, Map<String, String> filters) {
  bool accepts(String group, String value) =>
      filters[group] == null ||
      filters[group] == '全部' ||
      filters[group] == value;
  if (!accepts('身份', p.role) ||
      !accepts('性别', p.gender) ||
      !accepts('音色', p.tone)) {
    return false;
  }
  final age = p.age;
  final band = age <= 25
      ? '18-25岁'
      : age <= 30
      ? '26-30岁'
      : age <= 35
      ? '31-35岁'
      : age <= 40
      ? '36-40岁'
      : '40岁以上';
  if (!accepts('年龄', band)) return false;
  final skill = filters['技能'];
  if (skill != null && skill != '全部' && !p.skills.contains(skill)) return false;
  final price = p.coinsPerMinute;
  if (!accepts(
    '价格',
    price < 30
        ? '30币以下'
        : price > 60
        ? '60币以上'
        : '30-60币',
  )) {
    return false;
  }
  return switch (tab) {
    '精选' => true,
    '活跃' => p.online,
    '新人' => p.newcomer,
    '附近' => p.nearby,
    _ => p.skills.contains(tab),
  };
}

Future<Map<String, String>?> showFilters(
  BuildContext context,
  Map<String, String> saved,
) {
  final draft = {...saved};
  return showModalBottomSheet<Map<String, String>>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => FractionallySizedBox(
        heightFactor: .823,
        child: Container(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff411b6b), Color(0xff220634)],
              stops: [0, .35],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
                    children: [
                      for (final group in filterGroups.entries) ...[
                        Text(
                          group.key,
                          style: const TextStyle(color: dim, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        LayoutBuilder(
                          builder: (_, constraints) => Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final value in group.value)
                                GestureDetector(
                                  onTap: () =>
                                      update(() => draft[group.key] = value),
                                  child: Container(
                                    width: (constraints.maxWidth - 36) / 4,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      gradient:
                                          (draft[group.key] ?? '全部') == value
                                          ? highlight
                                          : null,
                                      color: (draft[group.key] ?? '全部') == value
                                          ? null
                                          : Colors.white.withValues(
                                              alpha: .065,
                                            ),
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        value,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color:
                                              (draft[group.key] ?? '全部') ==
                                                  value
                                              ? Colors.white
                                              : dim,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: highlight,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      foregroundColor: Colors.white,
                    ).copyWith(overlayColor: phoneOverlay),
                    onPressed: () => Navigator.pop(context, draft),
                    child: const Text(
                      '确定',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
