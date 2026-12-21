// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $QueriesTable extends Queries
    with TableInfo<$QueriesTable, SearchRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QueriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountMeta = const VerificationMeta(
    'account',
  );
  @override
  late final GeneratedColumn<String> account = GeneratedColumn<String>(
    'account',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _termMeta = const VerificationMeta('term');
  @override
  late final GeneratedColumn<String> term = GeneratedColumn<String>(
    'term',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedMeta = const VerificationMeta(
    'updated',
  );
  @override
  late final GeneratedColumn<int> updated = GeneratedColumn<int>(
    'updated',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [account, term, updated];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'queries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account')) {
      context.handle(
        _accountMeta,
        account.isAcceptableOrUnknown(data['account']!, _accountMeta),
      );
    } else if (isInserting) {
      context.missing(_accountMeta);
    }
    if (data.containsKey('term')) {
      context.handle(
        _termMeta,
        term.isAcceptableOrUnknown(data['term']!, _termMeta),
      );
    } else if (isInserting) {
      context.missing(_termMeta);
    }
    if (data.containsKey('updated')) {
      context.handle(
        _updatedMeta,
        updated.isAcceptableOrUnknown(data['updated']!, _updatedMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {account, term};
  @override
  SearchRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchRecord(
      account: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account'],
      )!,
      term: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}term'],
      )!,
      updated: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated'],
      )!,
    );
  }

  @override
  $QueriesTable createAlias(String alias) {
    return $QueriesTable(attachedDatabase, alias);
  }
}

class SearchRecord extends DataClass implements Insertable<SearchRecord> {
  final String account;
  final String term;
  final int updated;
  const SearchRecord({
    required this.account,
    required this.term,
    required this.updated,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account'] = Variable<String>(account);
    map['term'] = Variable<String>(term);
    map['updated'] = Variable<int>(updated);
    return map;
  }

  QueriesCompanion toCompanion(bool nullToAbsent) {
    return QueriesCompanion(
      account: Value(account),
      term: Value(term),
      updated: Value(updated),
    );
  }

  factory SearchRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchRecord(
      account: serializer.fromJson<String>(json['account']),
      term: serializer.fromJson<String>(json['term']),
      updated: serializer.fromJson<int>(json['updated']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'account': serializer.toJson<String>(account),
      'term': serializer.toJson<String>(term),
      'updated': serializer.toJson<int>(updated),
    };
  }

  SearchRecord copyWith({String? account, String? term, int? updated}) =>
      SearchRecord(
        account: account ?? this.account,
        term: term ?? this.term,
        updated: updated ?? this.updated,
      );
  SearchRecord copyWithCompanion(QueriesCompanion data) {
    return SearchRecord(
      account: data.account.present ? data.account.value : this.account,
      term: data.term.present ? data.term.value : this.term,
      updated: data.updated.present ? data.updated.value : this.updated,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchRecord(')
          ..write('account: $account, ')
          ..write('term: $term, ')
          ..write('updated: $updated')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(account, term, updated);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchRecord &&
          other.account == this.account &&
          other.term == this.term &&
          other.updated == this.updated);
}

class QueriesCompanion extends UpdateCompanion<SearchRecord> {
  final Value<String> account;
  final Value<String> term;
  final Value<int> updated;
  final Value<int> rowid;
  const QueriesCompanion({
    this.account = const Value.absent(),
    this.term = const Value.absent(),
    this.updated = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QueriesCompanion.insert({
    required String account,
    required String term,
    required int updated,
    this.rowid = const Value.absent(),
  }) : account = Value(account),
       term = Value(term),
       updated = Value(updated);
  static Insertable<SearchRecord> custom({
    Expression<String>? account,
    Expression<String>? term,
    Expression<int>? updated,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (account != null) 'account': account,
      if (term != null) 'term': term,
      if (updated != null) 'updated': updated,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QueriesCompanion copyWith({
    Value<String>? account,
    Value<String>? term,
    Value<int>? updated,
    Value<int>? rowid,
  }) {
    return QueriesCompanion(
      account: account ?? this.account,
      term: term ?? this.term,
      updated: updated ?? this.updated,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (account.present) {
      map['account'] = Variable<String>(account.value);
    }
    if (term.present) {
      map['term'] = Variable<String>(term.value);
    }
    if (updated.present) {
      map['updated'] = Variable<int>(updated.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QueriesCompanion(')
          ..write('account: $account, ')
          ..write('term: $term, ')
          ..write('updated: $updated, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $QueriesTable queries = $QueriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [queries];
}

typedef $$QueriesTableCreateCompanionBuilder = QueriesCompanion Function({
  required String account,
  required String term,
  required int updated,
  Value<int> rowid,
});
typedef $$QueriesTableUpdateCompanionBuilder = QueriesCompanion Function({
  Value<String> account,
  Value<String> term,
  Value<int> updated,
  Value<int> rowid,
});

class $$QueriesTableFilterComposer
    extends Composer<_$AppDatabase, $QueriesTable> {
  $$QueriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get term => $composableBuilder(
    column: $table.term,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updated => $composableBuilder(
    column: $table.updated,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QueriesTableOrderingComposer
    extends Composer<_$AppDatabase, $QueriesTable> {
  $$QueriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get account => $composableBuilder(
    column: $table.account,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get term => $composableBuilder(
    column: $table.term,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updated => $composableBuilder(
    column: $table.updated,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QueriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $QueriesTable> {
  $$QueriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get account =>
      $composableBuilder(column: $table.account, builder: (column) => column);

  GeneratedColumn<String> get term =>
      $composableBuilder(column: $table.term, builder: (column) => column);

  GeneratedColumn<int> get updated =>
      $composableBuilder(column: $table.updated, builder: (column) => column);
}

class $$QueriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QueriesTable,
          SearchRecord,
          $$QueriesTableFilterComposer,
          $$QueriesTableOrderingComposer,
          $$QueriesTableAnnotationComposer,
          $$QueriesTableCreateCompanionBuilder,
          $$QueriesTableUpdateCompanionBuilder,
          (
            SearchRecord,
            BaseReferences<_$AppDatabase, $QueriesTable, SearchRecord>,
          ),
          SearchRecord,
          PrefetchHooks Function()
        > {
  $$QueriesTableTableManager(_$AppDatabase db, $QueriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QueriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QueriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QueriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> account = const Value.absent(),
                Value<String> term = const Value.absent(),
                Value<int> updated = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QueriesCompanion(
                account: account,
                term: term,
                updated: updated,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String account,
                required String term,
                required int updated,
                Value<int> rowid = const Value.absent(),
              }) => QueriesCompanion.insert(
                account: account,
                term: term,
                updated: updated,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QueriesTable, SearchRecord>(table),
                  BaseReferences<_$AppDatabase, $QueriesTable, SearchRecord>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QueriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QueriesTable,
      SearchRecord,
      $$QueriesTableFilterComposer,
      $$QueriesTableOrderingComposer,
      $$QueriesTableAnnotationComposer,
      $$QueriesTableCreateCompanionBuilder,
      $$QueriesTableUpdateCompanionBuilder,
      (
        SearchRecord,
        BaseReferences<_$AppDatabase, $QueriesTable, SearchRecord>,
      ),
      SearchRecord,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$QueriesTableTableManager get queries =>
      $$QueriesTableTableManager(_db, _db.queries);
}
