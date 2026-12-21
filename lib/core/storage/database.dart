import 'package:drift/drift.dart';
part 'database.g.dart';

@DataClassName("SearchRecord")
class Queries extends Table {
  TextColumn get account => text()();
  TextColumn get term => text()();
  IntColumn get updated => integer()();
  @override
  Set<Column> get primaryKey => {account, term};
}

@DriftDatabase(tables: [Queries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);
  @override
  int get schemaVersion => 1;

  Future<List<String>> recent(String account) async {
    final rows =
        await (select(queries)
              ..where((q) => q.account.equals(account))
              ..orderBy([(q) => OrderingTerm.desc(q.updated)])
              ..limit(8))
            .get();
    return rows.map((r) => r.term).toList();
  }

  Future<void> remember(String account, String term) => transaction(() async {
    await into(queries).insertOnConflictUpdate(
      SearchRecord(
        account: account,
        term: term,
        updated: DateTime.now().microsecondsSinceEpoch,
      ),
    );
    final keep = await recent(account);
    await (delete(
      queries,
    )..where((q) => q.account.equals(account) & q.term.isNotIn(keep))).go();
  });
}
