// Opt-in test against a disposable local Laravel Go + PostgreSQL instance.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/core/rtc/engine.dart';
import 'package:metting_flutter/core/rtc/session.dart';
import 'package:metting_flutter/core/storage/local_store.dart';
import 'package:metting_flutter/features/operations/ledger.dart';
import 'package:metting_flutter/shared/models.dart';

import 'local_admin.dart';
import 'rtc_fake.dart';

const origin = 'http://127.0.0.1:18082';
const prefix = '/api/v1';
const management = '/api/admin/v1';

class _Device extends Fake implements LocalStore {
  String? token;
  @override
  Future<void> saveToken(String? value) async {
    token = value;
  }

  @override
  Future<String?> readToken() async => token;
}

Dio http() {
  final client = Dio(
    BaseOptions(
      baseUrl: origin,
      headers: {'Accept': 'application/json'},
      followRedirects: false,
      connectTimeout: const Duration(seconds: 4),
    ),
  );
  addTearDown(() => client.close(force: true));
  return client;
}

Future<ProviderContainer> _app(_Device device) async {
  final container = ProviderContainer(
    overrides: [
      storageProvider.overrideWithValue(
        DemoStorage(null, null, origin, session: device, core: true),
      ),
    ],
  );
  addTearDown(container.dispose);
  final a = container.read(ledgerProvider.notifier);
  await a.sync();
  expect(a.userId, isNotEmpty);
  return container;
}

Future<void> review(
  Dio admin,
  String section,
  FlowItem row,
  String status,
) async {
  final path = '$management/$section/records';
  final list = await admin.get(path);
  expect((list.data['rows'] as List).any((e) => e['id'] == row.id), isTrue);
  final response = await admin.post(
    '$path/${row.id}/reviews',
    data: {'status': status, 'note': '联调审核'},
  );
  expect(response.data['status'], status);
}

// Only for an isolated server with a disposable test signing key.
Future<void> _voiceLink(Ledger seller, Ledger buyer, String order) async {
  const provider = String.fromEnvironment(
    'RTC_TEST_PROVIDER',
    defaultValue: 'trtc',
  );
  final a = MockRtcEngine(), b = MockRtcEngine();
  RtcSession link(Ledger owner, MockRtcEngine media, {String? invitation}) =>
      RtcSession(
        scene: RtcScene.call,
        id: order,
        invitation: invitation,
        send: owner.rtcClient!.command,
        requestMicrophone: () async => true,
        factory: (name) {
          expect(name, provider);
          return media;
        },
      );
  final caller = link(buyer, b);
  addTearDown(caller.close);
  await caller.start();
  expect(caller.status, RtcStatus.ringing, reason: caller.error);
  expect(b.grant, isNull);
  final incoming = await seller.rtcClient!.get('/rtc/incoming');
  expect(incoming['orderId'], order);
  final callee = link(seller, a, invitation: incoming['sessionId']);
  addTearDown(callee.close);
  await callee.start();
  expect(callee.status, RtcStatus.incoming, reason: callee.error);
  await callee.answer();
  await caller.poll();
  expect(callee.active, true, reason: callee.error);
  expect(caller.active, true, reason: caller.error);
  expect(a.grant!.provider, provider);
  expect(b.grant!.provider, provider);
  expect(a.grant!.channel, b.grant!.channel);
  expect(a.grant!.userId, seller.userId);
  expect(b.grant!.userId, buyer.userId);
  if (provider == 'agora') {
    expect(a.grant!.credentials.keys, unorderedEquals(['appId', 'token']));
    expect(a.grant!.credentials['token'], startsWith('007'));
    expect(b.grant!.credentials['token'], startsWith('007'));
    expect(a.grant!.credentials['token'], isNot(b.grant!.credentials['token']));
  } else {
    expect(a.grant!.credentials['privateMapKey'], isNotEmpty);
    expect(b.grant!.credentials['userSig'], isNotEmpty);
  }
  await caller.close();
  await callee.poll();
  expect(callee.ended, true);
  await callee.close();
  expect(a.capturing || b.capturing, false);
}

void main() {
  test('模拟开通、商品、任务与账户概览和可回溯的后台操作历史', () async {
    final admin = http();
    await loginOperator(admin);
    final device = _Device();
    final c = await _app(device);
    final a = c.read(ledgerProvider.notifier);
    Book state() => c.read(ledgerProvider);
    Future<bool> reward(String name) =>
        a.submit('/wallet/rewards', {'category': name});
    expect(await reward('每日签到'), true, reason: a.failure);
    expect(await reward('每日签到'), false);
    expect(await reward('发布1条动态'), false);
    expect(await a.ticket('post', '发布动态', '联调动态'), true);
    expect(await reward('发布1条动态'), true, reason: a.failure);
    expect(await reward('邀请积分兑换'), false);
    expect(await reward('模拟好友加入'), true);
    expect(state().number('邀请分'), 10);
    expect(await reward('邀请积分兑换'), true);
    expect(state().number('邀请分'), 0);
    expect(state().coins, 2035);
    const sku = {'category': '玫瑰气泡'};
    expect(await a.submit('/wallet/purchases', sku), true);
    expect(await a.submit('/wallet/purchases', sku), false);
    expect(state().coins, 1915);
    const vip = {'category': '开通会员', 'provider': '钻石', 'months': 1};
    expect(await a.submit('/wallet/purchases', {...vip, 'months': 12}), false);
    expect(state().vip, false);
    expect(await a.submit('/wallet/purchases', vip), true);
    expect(state().vip, true);
    expect(state().available, 300);
    expect(
      await a.submit('/wallet/withdrawals', {
        'provider': '银行卡',
        'identityVerified': true,
        'diamonds': 150,
      }),
      true,
    );
    final draw = state().last('withdraw')!;
    await review(admin, 'wallet', draw, '已打款');
    await a.sync();
    expect(state().available, 150);
    expect(state().frozen, 0);
    final events = await admin.get(
      '$management/events',
      queryParameters: {'recordId': draw.id},
    );
    expect((events.data['items'] as List).map((e) => e['status']), [
      '已打款',
      '待审核',
    ]);
    final overview = await admin.get('$management/overview');
    expect(overview.data['accounts'], greaterThanOrEqualTo(1));
    final adminPage = await admin.get(
      '/admin/wallet',
      options: Options(
        responseType: ResponseType.plain,
        headers: {'Accept': 'text/html'},
      ),
    );
    expect(
      (adminPage.data as String)
          .replaceAll('&quot;', '"')
          .contains('"core":true'),
      true,
    );
  });

  test('陪伴师与买家使用独立设备，审核后才能挂牌，完成后确认结算，申诉只退一次', () async {
    final admin = http();
    await loginOperator(admin);
    final device = _Device();
    final seller = await _app(device);
    final buyer = await _app(_Device());
    final a = seller.read(ledgerProvider.notifier);
    final b = buyer.read(ledgerProvider.notifier);
    Book s() => seller.read(ledgerProvider);
    Book c() => buyer.read(ledgerProvider);
    const apply = {
      'agreed': true,
      'phoneVerified': true,
      'identityVerified': true,
      'voiceVerified': true,
    };
    const skill = {
      'agreed': true,
      'voiceVerified': true,
      'service': '语音聊天',
      'intro': '测试用服务',
      'rate': 20,
    };
    expect(await a.submit('/companion/skills', skill), false);
    expect(
      await a.submit('/companion/applications', apply),
      true,
      reason: a.failure,
    );
    expect(await a.submit('/companion/applications', apply), false);
    expect(c().last('apply'), isNull);
    await review(admin, 'companions', s().last('apply')!, '已通过');
    await a.sync();
    expect(s().joined, true);
    expect(await a.submit('/companion/skills', skill), true, reason: a.failure);
    expect(await a.submit('/companion/availability', {'enabled': true}), false);
    await review(admin, 'companions', s().last('skill')!, '已通过');
    expect(
      await a.submit('/companion/availability', {'enabled': true}),
      true,
      reason: a.failure,
    );
    expect(
      (await b.offers()).any(
        (o) => o['sellerId'] == a.userId && o['rate'] == 20,
      ),
      true,
    );
    final input = {
      'sellerId': a.userId,
      'service': '语音聊天',
      'maxMinutes': 5,
      'rate': 20,
    };
    expect(await b.submit('/orders', {...input, 'rate': 1}), false);
    Future<void> complete() async {
      expect(await b.submit('/orders', input), true, reason: b.failure);
      expect(c().reserved, 100);
      expect(await b.decide(c().last('order')!, '待服务'), false);
      await a.sync();
      for (final status in ['待服务', '服务中', '已完成']) {
        expect(
          await a.decide(s().last('income')!, status),
          true,
          reason: a.failure,
        );
        if (const bool.fromEnvironment('RTC_TEST') && status == '待服务') {
          await b.sync();
          expect(c().last('order')!.pairedOrder, true);
          expect(s().last('income')!.pairedOrder, true);
          await _voiceLink(a, b, c().last('order')!.id);
          await b.sync();
          expect(c().reserved, 100);
          expect(c().last('order')!.status, '待服务');
        }
      }
      await b.sync();
      expect(c().reserved, 0);
    }

    await complete();
    expect(c().coins, 1926);
    expect(s().available, 1500);
    expect(await b.decide(c().last('order')!, '已结算'), true);
    await a.sync();
    expect(s().available, 1570);
    expect(await b.decide(c().last('order')!, '申诉中', reason: '拒绝重复处理'), false);
    await complete();
    expect(await b.decide(c().last('order')!, '申诉中', reason: '订单异常'), true);
    final disputed = c().last('order')!;
    await review(admin, 'service', disputed, '已退款');
    final duplicate = await admin.post(
      '$management/service/records/${disputed.id}/reviews',
      data: {'status': '已退款', 'note': '重复操作'},
      options: Options(validateStatus: (_) => true),
    );
    expect(duplicate.statusCode, 409);
    await b.sync();
    expect(c().coins, 1926);
    expect(await a.submit('/companion/availability', {'enabled': false}), true);
    expect(await b.submit('/orders', input), false);
    final restored = await _app(device);
    expect(restored.read(ledgerProvider).available, 1570);
    expect(restored.read(ledgerProvider).joined, true);
    expect(await b.ticket('support', '客服咨询', '测试工单'), true);
    await review(admin, 'tickets', c().last('support')!, '已处理');
    await b.sync();
    expect(c().last('support')!.note, '联调审核');
  });

  test('服务端校验权限、套餐、重复请求、并发提现、退款与冻结金额', () async {
    final admin = http();
    final device = _Device();
    final container = await _app(device);
    final a = container.read(ledgerProvider.notifier);
    Book state() => container.read(ledgerProvider);
    final api = http();
    api.options.headers['Authorization'] = 'Bearer ${device.token}';
    final accept = Options(validateStatus: (_) => true);
    expect(
      (await admin.get(
        '$management/wallet/records',
        options: accept,
      )).statusCode,
      401,
    );
    expect(
      (await api.get('$management/wallet/records', options: accept)).statusCode,
      403,
    );
    await loginOperator(admin);
    expect(
      (await admin.get('$prefix/wallet', options: accept)).statusCode,
      401,
    );
    Future<Response> write(String path, String key, Json data) => api.post(
      '$prefix$path',
      data: data,
      options: Options(
        validateStatus: (_) => true,
        headers: {'Idempotency-Key': key},
      ),
    );
    const pack = {
      'packageId': 'c12',
      'provider': '微信',
      'amount': 999999,
      'status': '已审核',
    };
    final requests = await Future.wait(
      List.generate(6, (_) => write('/wallet/recharges', 'key-1', pack)),
    );
    expect(requests.map((r) => r.statusCode).toSet(), {200});
    expect(requests.map((r) => r.data['id']).toSet(), hasLength(1));
    expect(requests.first.data['coins'], 216);
    expect(
      (await write('/wallet/recharges', 'key-1', {
        ...pack,
        'packageId': 'c68',
      })).statusCode,
      409,
    );
    expect(
      (await write('/wallet/recharges', 'key-2', {
        ...pack,
        'packageId': 'unknown',
      })).statusCode,
      422,
    );
    expect(
      (await write('/wallet/exchanges', '', {'diamonds': 100})).statusCode,
      422,
    );
    expect(await a.submit('/wallet/exchanges', {'diamonds': 100}), true);
    expect(state().coins, 2332);
    const draw = {'provider': '支付宝', 'identityVerified': true, 'diamonds': 900};
    final draws = await Future.wait([
      write('/wallet/withdrawals', 'a', draw),
      write('/wallet/withdrawals', 'b', draw),
    ]);
    expect(draws.map((r) => r.statusCode).toSet(), {200, 422});
    await a.sync();
    expect(state().available, 500);
    expect(state().frozen, 900);
    final id = state().last('withdraw')!.id;
    final path = '$management/wallet/records/$id/reviews';
    const reject = {'status': '已驳回', 'note': '退回测试'};
    final cross = await admin.post(
      '$management/companions/records/$id/reviews',
      data: reject,
      options: accept,
    );
    expect(cross.statusCode, 404);
    final reviews = await Future.wait([
      for (int i = 0; i < 2; i++)
        admin.post(path, data: reject, options: accept),
    ]);
    expect(reviews.map((r) => r.statusCode).toSet(), {200, 409});
    await a.sync();
    expect(state().available, 1400);
    expect(state().frozen, 0);
    expect(
      await a.submit('/orders', {
        'sellerId': 'u3',
        'service': '王者荣耀',
        'maxMinutes': 30,
      }),
      true,
    );
    final order = state().last('order')!;
    expect(order.amount, 640);
    final other = http();
    final session = await other.post('$prefix/preview/sessions', data: {});
    other.options.headers['Authorization'] =
        'Bearer ${session.data['accessToken']}';
    expect(
      (await other.get(
        '$prefix/orders/${order.id}',
        options: accept,
      )).statusCode,
      404,
    );
    expect(await a.decide(order, '已取消'), true);
    expect(state().coins, 2332);
    expect(await a.sendGift(18, '玫瑰', 2, 1, '主页 · 联调'), true);
    expect(state().coins, 2314);
    final entries = await api.get('$prefix/wallet/entries?limit=2');
    expect(entries.data['items'], hasLength(2));
    final next = await api.get(
      '$prefix/wallet/entries',
      queryParameters: {'cursor': entries.data['nextCursor']},
    );
    expect(next.data['items'], hasLength(5));
  });
}
