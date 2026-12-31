import 'dart:async';
import 'dart:convert';
import 'dart:math' show max;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api.dart';
import '../../core/network/preview_client.dart';
import '../../core/storage/local_store.dart';
import '../../shared/models.dart';

const packs = [
  (12, 198, 18),
  (68, 1132, 98),
  (128, 2150, 168),
  (288, 4862, 356),
  (518, 8732, 666),
  (998, 17038, 1088),
  (2888, 49628, 2890),
  (4998, 85680, 5288),
];
const channels = ['支付宝', '微信', '抖音'];
const _key = 'meeting.demo.u7.ledger.v1';
const coreApi = bool.fromEnvironment('CORE_API');
const _server = String.fromEnvironment('PREVIEW_URL');

String? previewOrigin() {
  if (!useMock) return null;
  final uri = _server.isNotEmpty
      ? Uri.tryParse(_server)
      : kIsWeb && Uri.base.path.startsWith('/preview/')
      ? Uri.base
      : null;
  if (uri == null ||
      !['127.0.0.1', 'localhost', '10.0.2.2'].contains(uri.host) ||
      !['http', 'https'].contains(uri.scheme)) {
    return null;
  }
  return uri.origin;
}

class DemoStorage {
  DemoStorage(
    this.prefs,
    this.saved,
    this.origin, {
    this.session,
    this.core = coreApi,
  });
  final bool core;
  String get key => core ? '$_key.core.$origin' : _key;
  final LocalStore? session;
  final SharedPreferencesAsync? prefs;
  final String? saved, origin;
  static Future<DemoStorage> open() async {
    final prefs = SharedPreferencesAsync();
    final origin = previewOrigin();
    final scope = coreApi ? 'core' : 'preview';
    return DemoStorage(
      prefs,
      await prefs.getString(coreApi ? '$_key.core.$origin' : _key),
      origin,
      session: origin == null ? null : DeviceStore('$scope.$origin'),
    );
  }
}

final storageProvider = Provider<DemoStorage?>((_) => null);
final ledgerProvider = NotifierProvider<Ledger, Book>(Ledger.new);
final syncStatus = NotifierProvider<SyncStatus, String>(SyncStatus.new);

class SyncStatus extends Notifier<String> {
  @override
  String build() => '本机演示';
  void show(String text) {
    if (state != text) state = text;
  }
}

class FlowItem {
  const FlowItem(
    this.id,
    this.kind,
    this.title,
    this.detail,
    this.status,
    this.amount,
    this.unit,
    this.created,
    this.updated, {
    this.note = '',
    this.operatorName = '',
    this.pairedOrder = false,
    this.awaitingSettlement = false,
  });
  final String id, kind, title, detail, status, unit, note, operatorName;
  final bool pairedOrder;
  final int amount, created, updated;
  final bool awaitingSettlement;
  DateTime get date => DateTime.fromMillisecondsSinceEpoch(created);
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'title': title,
    'detail': detail,
    'status': status,
    'amount': amount,
    'unit': unit,
    'created': created,
    'updated': updated,
    'operator': operatorName,
    if (pairedOrder) 'canVoiceCall': true,
    if (awaitingSettlement) 'awaitingSettlement': true,
    'note': note,
  };
  // Only the admin can supply review metadata, even during a resync.
  bool get canSubmit =>
      operatorName.isEmpty && (kind != 'post' || status == '待处理');
  Json submission() => toJson()
    ..remove('canVoiceCall')
    ..remove('operator')
    ..remove('note');

  factory FlowItem.fromJson(Json j) => FlowItem(
    j['id'],
    j['kind'],
    j['title'],
    j['detail'],
    j['status'],
    j['amount'],
    j['unit'],
    j['created'],
    j['updated'],
    note: j['note'] ?? '',
    operatorName: j['operator'] ?? '',
    pairedOrder: j['canVoiceCall'] == true,
    awaitingSettlement: j['awaitingSettlement'] == true,
  );
  FlowItem change(
    String next, {
    String? memo,
    String? actor,
    String? description,
  }) => FlowItem(
    id,
    kind,
    title,
    description ?? detail,
    next,
    amount,
    unit,
    created,
    max(updated + 1, DateTime.now().millisecondsSinceEpoch),
    note: memo ?? note,
    operatorName: actor ?? operatorName,
    pairedOrder: pairedOrder && (next == '待服务' || next == '服务中'),
    awaitingSettlement: awaitingSettlement,
  );
  bool get cancelled => const ['已取消', '已拒绝', '已退款', '已驳回'].contains(status);
  bool get pending => const ['待审核', '待处理', '申诉中'].contains(status);
  int get gold {
    if (cancelled) return 0;
    return switch (kind) {
      'recharge' || 'reward' => unit == '金币' ? amount : 0,
      'purchase' || 'gift' || 'order' => unit == '金币' ? -amount : 0,
      'exchange' => amount * 9 ~/ 10,
      _ => 0,
    };
  }

  int get diamonds {
    if (cancelled) return 0;
    return switch (kind) {
      'income' =>
        (status == '已完成' && !awaitingSettlement ||
                status == '已结算' ||
                status == '申诉驳回')
            ? amount
            : 0,
      'withdraw' || 'exchange' || 'purchase' => unit == '钻石' ? -amount : 0,
      _ => 0,
    };
  }
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

extension PublicProfileId on Profile {
  // Keep URLs and repository calls on the internal fixture key.
  String get publicId => useMock && id == 'u7' ? '1000007' : id;
}

class Book {
  const Book({this.rows = const [], this.values = const {}});
  final List<FlowItem> rows;
  final Map<String, String> values;
  String value(String key, [String fallback = '']) => values[key] ?? fallback;
  String get activeDecoration => value('佩戴', useMock ? '皇冠头像框' : '');
  bool ownsDecoration(String title) =>
      (useMock && title == '皇冠头像框') ||
      rows.any((r) => r.kind == 'purchase' && r.title == title);
  bool on(String name, [bool initial = false]) =>
      value(name, initial ? '1' : '0') == '1';
  int number(String key) => int.tryParse(value(key)) ?? 0;
  FlowItem? last(String kind) => rows.where((r) => r.kind == kind).firstOrNull;
  bool get joined => last('apply')?.status == '已通过';
  FlowItem? get skill =>
      rows.where((r) => r.kind == 'skill' && r.status == '已通过').firstOrNull;
  int get coins => values.containsKey('服务金币')
      ? number('服务金币')
      : rows.fold(2026, (v, r) => v + r.gold);
  int get available => values.containsKey('服务钻石')
      ? number('服务钻石')
      : rows.fold(1500, (v, r) => v + r.diamonds);
  int get frozen => values.containsKey('服务冻结')
      ? number('服务冻结')
      : rows
            .where((r) => r.kind == 'withdraw' && r.pending)
            .fold(0, (v, r) => v + r.amount);
  int get reserved => values.containsKey('服务预留')
      ? number('服务预留')
      : rows
            .where(
              (r) =>
                  r.kind == 'order' && ['待接单', '待服务', '服务中'].contains(r.status),
            )
            .fold(0, (v, r) => v + r.amount);
  bool earnedToday(String title) => rows.any(
    (r) =>
        r.kind == 'reward' &&
        r.title == title &&
        sameDay(r.date, DateTime.now()),
  );
  int get giftToday => rows
      .where((r) => r.kind == 'gift' && sameDay(r.date, DateTime.now()))
      .fold(0, (v, r) => v + r.amount);
  int get spent => rows.where((r) => r.gold < 0).fold(0, (v, r) => v - r.gold);
  // Mock display history predates the ledger. It does not grant rewards or coins.
  int get wealthPoints => (useMock ? 23000 : 0) + 5 * spent;
  int get wealthLevel => wealthPoints ~/ 1000;
  bool get vip => number('会员到期') > DateTime.now().millisecondsSinceEpoch;
  bool get teen => on('青少年模式');
  bool get eligible => on('实名认证') && on('声音鉴定') && on('手机认证', true) && !teen;
  bool get availableForWork => joined && skill != null && on('接单') && !teen;
  int get cooldown {
    final record = last('apply');
    if (record?.status != '已驳回') return 0;
    final ms =
        record!.updated +
        const Duration(days: 15).inMilliseconds -
        DateTime.now().millisecondsSinceEpoch;
    return (ms / Duration.millisecondsPerDay).ceil().clamp(0, 15);
  }

  String? giftError(int amount) {
    if (teen) return '青少年模式下不可消费';
    if (amount <= 0 || amount > coins) return '模拟金币不足';
    if (number('单次限额') > 0 && amount > number('单次限额')) return '超过单次礼物打赏限额';
    if (number('单日限额') > 0 && giftToday + amount > number('单日限额')) {
      return '超过单日礼物打赏限额';
    }
    return null;
  }

  String get reminderMode => value('提醒方式', '系统通知+弹窗通知');
  List<int> get photos =>
      value('相册')
          .split(',')
          .map(int.tryParse)
          .whereType<int>()
          .where((id) => id >= 1 && id <= 16)
          .take(6)
          .toList();
  bool remind(int amount) =>
      number('打赏提醒') > 0 &&
      giftToday < number('打赏提醒') &&
      giftToday + amount >= number('打赏提醒');
  Profile profile(Profile user) => user.copyWith(
    name: value('昵称', user.name),
    bio: value('个性签名', user.bio),
    city: value('家乡', user.city),
    gender: value('性别', user.gender),
    avatar: number('头像') == 0 ? user.avatar : number('头像'),
    voiceUrl: on('声音鉴定')
        ? 'asset:assets/audio/${number("音色编号") % 3 + 1}.wav'
        : user.voiceUrl,
    age: number('年龄') == 0 ? user.age : number('年龄'),
    role: joined ? '陪伴师' : user.role,
    verified: on('实名认证', user.verified),
    skills: skill == null ? user.skills : [skill!.title],
    coinsPerMinute: skill?.amount ?? user.coinsPerMinute,
  );
  String encode() => jsonEncode({'rows': rows, 'values': values});
  static Book decode(String? source) {
    if (source == null) return const Book();
    try {
      final j = jsonDecode(source) as Json;
      return Book(
        rows: (j['rows'] as List).cast<Json>().map(FlowItem.fromJson).toList(),
        values: (j['values'] as Map).cast<String, String>(),
      );
    } catch (_) {
      return const Book();
    }
  }
}

class Ledger extends Notifier<Book> {
  DemoStorage? storage;
  PreviewClient? _http;
  bool _running = false, _dirty = true;
  Future<void> _saving = Future.value();
  bool get connected => _http != null || core;
  bool get core => storage?.core == true;
  PreviewClient? get rtcClient => core ? _http : null;
  bool _submitting = false;
  Future<void>? _reading;
  String? failure;
  String get userId => state.value('服务用户');
  PreviewClient get _client => _http ?? (throw StateError('未配置联调地址'));
  @override
  Book build() {
    storage = ref.watch(storageProvider);
    final origin = storage?.origin;
    if (core && origin == null) {
      scheduleMicrotask(() {
        if (ref.mounted) {
          ref.read(syncStatus.notifier).show('请配置本地 PREVIEW_URL');
        }
      });
    }
    if (origin != null) {
      _http = PreviewClient(origin, storage?.session);
      final timer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(sync()),
      );
      ref.onDispose(() {
        timer.cancel();
        _http?.close();
      });
      scheduleMicrotask(sync);
    }
    final saved = Book.decode(storage?.saved);
    if (core && !saved.values.containsKey('服务金币')) {
      return Book(
        rows: saved.rows,
        values: {
          ...saved.values,
          '服务金币': '0',
          '服务钻石': '0',
          '服务冻结': '0',
          '服务预留': '0',
        },
      );
    }
    return saved;
  }

  void _persist({bool publish = true}) {
    final prefs = storage?.prefs;
    if (prefs != null) {
      final data = state.encode();
      _saving = _saving
          .then((_) => prefs.setString(storage!.key, data))
          .catchError((Object e) {
            if (ref.mounted) ref.read(syncStatus.notifier).show('本地保存失败');
          });
    }
    if (publish && connected && !core) {
      _dirty = true;
      unawaited(sync());
    }
  }

  void setValues(Map<String, String> prefs) {
    state = Book(rows: state.rows, values: {...state.values, ...prefs});
    _persist(publish: false);
  }

  void flag(String field, bool value) => setValues({field: value ? '1' : '0'});
  Future<void> _readCore() async {
    final snapshot = await _client.get('/me/operations');
    if (!ref.mounted) return;
    final wallet = snapshot['wallet'] as Json;
    final remote = (snapshot['rows'] as List).cast<Json>().map(
      FlowItem.fromJson,
    );
    final rows = [
      ...remote,
      ...state.rows.where((r) => r.id.startsWith('local-')),
    ]..sort((a, b) => b.created.compareTo(a.created));
    final next = Book(
      rows: rows,
      values: {
        ...state.values,
        '服务用户': wallet['id'] as String,
        '会员到期': (wallet['vipUntil'] ?? 0).toString(),
        '邀请数': (wallet['invites'] ?? 0).toString(),
        '邀请分': (wallet['invitePoints'] ?? 0).toString(),
        '服务金币': wallet['available'].toString(),
        '服务钻石': wallet['diamonds'].toString(),
        '服务预留': wallet['reserved'].toString(),
        '服务冻结': wallet['frozen'].toString(),
        '接单': wallet['accepting'] == true ? '1' : '0',
      },
    );
    if (next.encode() != state.encode()) {
      state = next;
      _persist(publish: false);
    }
    ref.read(syncStatus.notifier).show('已连接联调库');
  }

  Future<void> _refresh() =>
      _reading ??= _readCore().whenComplete(() => _reading = null);

  Future<List<Json>> offers() async {
    final response = await _client.get('/companions');
    return (response['items'] as List).cast<Json>();
  }

  Future<bool> submit(String path, Json data) async {
    if (!core || _submitting) {
      failure = '正在提交，请稍候';
      return false;
    }
    _submitting = true;
    failure = null;
    try {
      final pending = _reading;
      if (pending != null) await pending;
      await _client.command(path, data);
      if (ref.mounted) {
        try {
          await _refresh();
        } catch (_) {
          if (ref.mounted) ref.read(syncStatus.notifier).show('已提交，等待同步最新结果');
        }
      }
      return true;
    } on DioException catch (error) {
      final body = error.response?.data;
      failure = switch (error.response?.statusCode) {
        401 => '设备会话已失效，请检查联调配置',
        404 => '未找到记录或服务未开启',
        409 || 422 =>
          body is Json && body['message'] is String
              ? body['message'] as String
              : '请检查金额和记录状态',
        _ => '暂时无法确认结果，请刷新后重试',
      };
      return false;
    } catch (_) {
      failure = '联调服务暂不可用';
      return false;
    } finally {
      _submitting = false;
    }
  }

  Future<bool> ticket(String category, String title, String content) async {
    if (core) {
      return submit('/tickets', {'category': category, 'content': content});
    }
    add(
      category,
      title,
      content,
      status: !connected && category == 'post' ? '已发布' : '待处理',
    );
    return true;
  }

  Future<bool> decide(FlowItem item, String status, {String? reason}) async {
    if (!core) return transition(item, status, reason: reason);
    final action = const {
      '待服务': 'accept',
      '已拒绝': 'reject',
      '已取消': 'cancel',
      '服务中': 'start',
      '已完成': 'finish',
      '申诉中': 'appeal',
      '已结算': 'confirm',
    }[status];
    if (action == null) return false;
    return submit('/orders/${item.id}/decision', {
      'action': action,
      'reason': ?reason,
    });
  }

  Future<void> sync() async {
    if (core) {
      if (_submitting || !ref.mounted) return;
      try {
        await _refresh();
      } catch (_) {
        if (ref.mounted) ref.read(syncStatus.notifier).show('后台未连接 · 将自动重试');
      }
      return;
    }
    final client = _http;
    if (client == null || _running || !ref.mounted) return;
    _running = true;
    try {
      final local = state.rows;
      if (local.isEmpty) return;
      final records = await client.records();
      if (!ref.mounted) return;
      final remote = {for (final r in records.map(FlowItem.fromJson)) r.id: r};
      bool changed = false;
      final merged = state.rows.map((r) {
        final decision = remote[r.id];
        if (decision != null &&
            decision.operatorName.isNotEmpty &&
            r.pending &&
            r.operatorName.isEmpty) {
          changed = true;
          return decision;
        }
        return r;
      }).toList();
      if (changed) {
        state = Book(rows: merged, values: state.values);
        _persist(publish: false);
      }
      if (_dirty ||
          merged.any((r) => r.canSubmit && !remote.containsKey(r.id))) {
        _dirty = false;
        final pending = merged
            .where(
              (r) =>
                  r.canSubmit &&
                  (remote[r.id] == null || r.updated > remote[r.id]!.updated),
            )
            .toList();
        for (var i = 0; i < pending.length; i += 100) {
          await client.submit(
            pending.skip(i).take(100).map((e) => e.submission()).toList(),
          );
        }
      }
      if (ref.mounted) ref.read(syncStatus.notifier).show('已同步演示后台');
    } catch (_) {
      _dirty = true;
      if (ref.mounted) ref.read(syncStatus.notifier).show('后台未连接 · 将自动重试');
    } finally {
      _running = false;
    }
  }

  FlowItem add(
    String kind,
    String title,
    String detail, {
    int amount = 0,
    String unit = '',
    String status = '已完成',
  }) {
    if (!useMock) throw StateError('仅限演示模式');
    final now = DateTime.now();
    final item = FlowItem(
      '${core ? "local-" : ""}${now.microsecondsSinceEpoch}-${state.rows.length}',
      kind,
      title,
      detail,
      status,
      amount,
      unit,
      now.millisecondsSinceEpoch,
      now.millisecondsSinceEpoch,
    );
    if (amount < 0 ||
        state.coins + item.gold < 0 ||
        state.available + item.diamonds < 0 ||
        state.teen &&
            (item.gold < 0 || item.diamonds < 0 || kind == 'recharge')) {
      throw StateError('请检查余额和消费设置');
    }
    state = Book(rows: [item, ...state.rows], values: state.values);
    _persist();
    return item;
  }

  bool claimDaily(String title, int coins, {int? checkInDay}) {
    if (state.earnedToday(title) || coins < 0) return false;
    final days = checkInDay == 18
        ? 3
        : checkInDay == 30
        ? 7
        : 0;
    final gift = checkInDay == 21
        ? '签到礼包'
        : checkInDay == 25
        ? '限定座驾'
        : null;
    final extra = days > 0 || gift != null;
    add(
      'reward',
      title,
      days > 0 ? '会员 $days 天' : gift ?? '任务中心',
      amount: extra ? 0 : coins,
      unit: extra ? '' : '金币',
      status: '已领取',
    );
    if (days > 0) {
      final from = max(
        state.number('会员到期'),
        DateTime.now().millisecondsSinceEpoch,
      );
      setValues({'会员到期': '${from + Duration(days: days).inMilliseconds}'});
    }
    if (gift != null) add('reward', gift, '福利中心', status: '已领取');
    return true;
  }

  Future<bool> sendGift(
    int amount,
    String giftName,
    int count,
    int people,
    String target,
  ) async {
    if (!core) {
      return gift(
        amount,
        '$giftName ×$count${people > 1 || target.startsWith("房间") ? " · $people人" : ""}',
        target,
      );
    }
    if (state.giftError(amount) != null) return false;
    final remind = state.remind(amount);
    final ok = await submit('/gifts', {
      'gift': giftName,
      'count': count,
      'people': people,
      'target': target,
    });
    if (ok && ref.mounted && remind && state.reminderMode.contains('系统通知')) {
      _reminder();
    }
    return ok;
  }

  void _reminder() {
    setValues({
      '提醒时间': DateTime.now().millisecondsSinceEpoch.toString(),
      '系统提醒': '今日礼物打赏已达到 ${state.number('打赏提醒')} 金币，请理性消费。',
    });
  }

  bool gift(int amount, String title, String target) {
    if (state.giftError(amount) != null) return false;
    if (state.remind(amount) && state.reminderMode.contains('系统通知')) {
      _reminder();
    }
    add('gift', title, target, amount: amount, unit: '金币');
    return true;
  }

  bool apply() {
    if (!state.eligible ||
        state.cooldown > 0 ||
        state.joined ||
        state.last('apply')?.pending == true) {
      return false;
    }
    add('apply', '陪伴师入驻', '演示用户 · 手机、实名、声音鉴定均已完成', status: '待审核');
    return true;
  }

  bool certify(String name, String intro, int price) {
    if (!state.joined ||
        state.last('skill')?.pending == true ||
        price < 1 ||
        price > 9999 ||
        intro.trim().isEmpty) {
      return false;
    }
    add('skill', name, intro, amount: price, unit: '金币', status: '待审核');
    return true;
  }

  bool exchange(int amount) {
    if (amount < 10 ||
        amount % 10 != 0 ||
        amount > state.available ||
        state.teen) {
      return false;
    }
    add(
      'exchange',
      '钻石兑换金币',
      '到账 ${amount * 9 ~/ 10} 金币',
      amount: amount,
      unit: '钻石',
    );
    return true;
  }

  bool withdraw(int amount, String channel) {
    if (!state.on('实名认证') ||
        amount < 100 ||
        amount > state.available ||
        state.teen) {
      return false;
    }
    add(
      'withdraw',
      '提现至$channel',
      '本人演示账户 · 不涉及真实收款',
      amount: amount,
      unit: '钻石',
      status: '待审核',
    );
    return true;
  }

  bool recharge(int pack, String channel) {
    if (state.teen ||
        pack < 0 ||
        pack >= packs.length ||
        !channels.contains(channel)) {
      return false;
    }
    final (yuan, base, extra) = packs[pack];
    add(
      'recharge',
      '$channel充值 ¥$yuan',
      '基础 $base 金币 · 赠送 $extra 金币',
      amount: base + extra,
      unit: '金币',
      status: '已到账',
    );
    return true;
  }

  bool transition(FlowItem item, String next, {String? reason}) {
    final live = state.rows.where((r) => r.id == item.id).firstOrNull;
    if (live == null ||
        live.status != item.status ||
        live.operatorName.isNotEmpty) {
      return false;
    }
    final permitted = switch (live.status) {
      '待接单' => ['待服务', if (live.kind == 'order') '已取消', '已拒绝'],
      '待服务' => ['服务中', '已取消'],
      '服务中' => ['已完成'],
      '已完成' => [if (live.kind == 'order') '申诉中'],
      _ => <String>[],
    };
    if (!['order', 'income'].contains(live.kind) || !permitted.contains(next)) {
      return false;
    }
    _replace(
      live.change(
        next,
        description: reason == null ? null : '${live.detail} · 申诉 $reason',
      ),
    );
    return true;
  }

  void _replace(FlowItem next) {
    state = Book(
      rows: state.rows.map((row) => row.id == next.id ? next : row).toList(),
      values: state.values,
    );
    _persist();
  }

  bool simulate(FlowItem item, bool pass) {
    if (connected) return false;
    final current = state.rows.where((r) => r.id == item.id).firstOrNull;
    if (current == null || !current.pending) return false;
    final status = switch (current.kind) {
      'withdraw' => pass ? '已打款' : '已驳回',
      'apply' || 'skill' => pass ? '已通过' : '已驳回',
      'order' => pass ? '已退款' : '申诉驳回',
      _ => pass ? '已处理' : '已驳回',
    };
    _replace(
      current.change(status, actor: '模拟审核', memo: pass ? '演示处理完成' : '请检查申请信息'),
    );
    return true;
  }
}
