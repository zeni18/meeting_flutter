// Run against an isolated local Laravel Go preview, never the demo in use.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/features/operations/ledger.dart';

import 'local_admin.dart';

const _adminRecords = '/api/admin/v1/preview/records';

void main() {
  test('本地联调：审核、提现驳回、订单退款、重复处理及重载', () async {
    const origin = 'http://127.0.0.1:18081';
    final api = Dio(
      BaseOptions(
        baseUrl: origin,
        connectTimeout: const Duration(seconds: 3),
        followRedirects: false,
        headers: {'Accept': 'application/json'},
      ),
    );
    addTearDown(() => api.close(force: true));
    final anonymous = await api.get(
      _adminRecords,
      options: Options(validateStatus: (_) => true),
    );
    expect(anonymous.statusCode, 401);
    await loginOperator(api);
    final c = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(DemoStorage(null, null, origin)),
      ],
    );
    addTearDown(c.dispose);
    final a = c.read(ledgerProvider.notifier);
    Book book() => c.read(ledgerProvider);
    Future<void> decide(FlowItem item, String status) async {
      final path = '$_adminRecords/${item.id}/reviews';
      final body = {'status': status, 'note': '本地回执'};
      for (var i = 0; i < 20; i++) {
        await a.sync();
        final res = await api.get<Map<String, dynamic>>(_adminRecords);
        if ((res.data!['rows'] as List).any(
          (r) => r['id'] == item.id && r['status'] == item.status,
        )) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final accepted = await api.post(path, data: body);
      expect(accepted.data['operator'], 'reviewer');
      final duplicate = await api.post(
        path,
        data: body,
        options: Options(validateStatus: (_) => true),
      );
      expect(duplicate.statusCode, 409);
      for (var i = 0; i < 20 && book().last(item.kind)!.status != status; i++) {
        await a.sync();
        if (book().last(item.kind)!.status != status) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      expect(book().last(item.kind)!.status, status);
      expect(book().last(item.kind)!.note, '本地回执');
    }

    a.flag('实名认证', true);
    a.flag('声音鉴定', true);
    expect(a.apply(), isTrue);
    await decide(book().last('apply')!, '已通过');
    expect(a.certify('聊天', '演示技能', 30), isTrue);
    await decide(book().last('skill')!, '已通过');
    a.flag('接单', true);
    expect(book().availableForWork, isTrue);
    expect(a.withdraw(500, '银行卡'), isTrue);
    expect(book().available, 1000);
    await decide(book().last('withdraw')!, '已驳回');
    expect(book().frozen, 0);
    expect(book().available, 1500);
    a.add('order', '演示订单', '本地', amount: 320, unit: '金币', status: '待接单');
    for (final status in ['待服务', '服务中', '已完成', '申诉中']) {
      expect(a.transition(book().last('order')!, status), isTrue);
    }
    expect(book().coins, 1706);
    await decide(book().last('order')!, '已退款');
    expect(book().coins, 2026);
    expect(Book.decode(book().encode()).coins, 2026);
  });
}
