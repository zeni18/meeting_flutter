import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/core/storage/database.dart';

void main() {
  test('搜索记录按账号分组、去重并保留最近八条', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    for (var i = 0; i < 10; i++) {
      await db.remember('A', 'test$i');
    }
    await db.remember('A', 'test5');
    final recent = await db.recent('A');
    expect(recent.length, 8);
    expect(recent.first, 'test5');
    expect(recent, isNot(contains('test0')));
    expect(await db.recent('B'), isEmpty);
  });
}
