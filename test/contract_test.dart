import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metting_flutter/core/network/api.dart';
import 'package:metting_flutter/core/network/mock_server.dart';
import 'package:metting_flutter/shared/repository.dart';

import '../tool/export_api.dart' as generator;

void main() {
  test('OpenAPI examples match live Mock and required schema fields', () async {
    final contract = await generator.buildContract();
    expect(
      jsonDecode(File('docs/openapi.json').readAsStringSync()),
      contract,
      reason: 'Run dart tool/export_api.dart after changing Mock endpoints',
    );
    void validate(Map schema, dynamic value) {
      final ref = schema[r'$ref'] as String?;
      if (ref != null) {
        validate(contract['components']['schemas'][ref.split('/').last], value);
        return;
      }
      if (schema.containsKey('enum')) expect(schema['enum'], contains(value));
      switch (schema['type']) {
        case 'object':
          expect(value, isA<Map>());
          for (final key in schema['required'] ?? []) {
            expect(value.containsKey(key), isTrue, reason: key);
          }
          for (final key in value.keys) {
            if (!schema['properties'].containsKey(key)) {
              expect(schema['additionalProperties'], isNot(false), reason: key);
              continue;
            }
            validate(schema['properties'][key], value[key]);
          }
        case 'array':
          expect(value, isA<List>());
          for (final v in value) {
            validate(schema['items'], v);
          }
        case 'string':
          expect(value, isA<String>());
          if (schema['format'] == 'date-time') {
            expect(DateTime.parse(value).isUtc, isTrue);
          }
          if (schema['minLength'] != null) {
            expect(value.length, greaterThanOrEqualTo(schema['minLength']));
          }
          if (schema['maxLength'] != null) {
            expect(value.length, lessThanOrEqualTo(schema['maxLength']));
          }
          if (schema['pattern'] != null) {
            expect(value, matches(schema['pattern']));
          }
        case 'boolean':
          expect(value, isA<bool>());
        case 'integer':
          expect(value, isA<int>());
          if (schema['minimum'] != null) {
            expect(value, greaterThanOrEqualTo(schema['minimum']));
          }
          if (schema['maximum'] != null) {
            expect(value, lessThanOrEqualTo(schema['maximum']));
          }
        default:
          fail('unexpected schema $schema');
      }
    }

    final statements = RegExp(r'^PREPARE ([a-z_]+)\(', multiLine: true)
        .allMatches(File('docs/backend/queries.sql').readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    final tables = RegExp(r'^CREATE TABLE (\w+)', multiLine: true)
        .allMatches(File('docs/backend/schema.sql').readAsStringSync())
        .map((m) => m[1]!)
        .toSet();
    final operations = <String>{}, base = <String>{}, mapped = <String>{};
    final stages = <String, int>{};
    final paths = contract['paths'] as Map<String, dynamic>;
    for (final entry in paths.entries) {
      final route = entry.key;
      final path = entry.value;
      expect(
        route,
        anyOf(
          startsWith('/api/v1/'),
          equals('/api/callback/payments/{provider}/events'),
        ),
      );
      expect(route, isNot(contains('/admin/')));
      for (final operation in path.values) {
        final id = operation['operationId'] as String;
        expect(operations.add(id), isTrue, reason: id);
        final stage = operation['x-stage'] as String;
        stages[stage] = (stages[stage] ?? 0) + 1;
        final targets = (operation['x-tables'] as List).cast<String>();
        expect(targets, isNotEmpty, reason: id);
        mapped.addAll(targets);
        final sql = operation['x-sql-statements'] as List? ?? [];
        if (stage == 'flutter') {
          base.add(id);
          expect(sql, isNotEmpty, reason: id);
        }
        for (final name in sql) {
          expect(statements, contains(name), reason: id);
        }
        for (final part in [
          if (operation['requestBody'] != null) operation['requestBody'],
          ...operation['responses'].values,
        ]) {
          final json = part['content']['application/json'];
          if (stage == 'flutter') {
            expect(json.containsKey('example'), isTrue, reason: id);
          }
          if (!json.containsKey('example')) continue;
          if (json['schema']['oneOf'] != null) {
            expect(id, 'sendMessage');
            final variants = json['schema']['oneOf'];
            validate(variants[0], json['example']);
            validate(variants[1], operation['x-media-example']);
          } else {
            validate(json['schema'], json['example']);
          }
        }
      }
    }
    expect(base, unorderedEquals(generator.bindings.keys));
    expect(mapped, unorderedEquals(tables));
    expect(stages, {'flutter': 14, 'mock': 2, 'proposed': 75});
  });
  test('登录失效、验证码错误和取消匹配', () async {
    final api = ApiClient(
      mock: true,
      server: MockServer(latency: Duration.zero),
    );
    addTearDown(() => api.dio.close());
    final repo = VoiceRepository(api);
    Matcher status(int n) => throwsA(
      isA<DioException>().having((e) => e.response?.statusCode, 'HTTP', n),
    );
    var expired = false;
    api.onExpired = () => expired = true;
    api.token = 'bad';
    await expectLater(repo.me(), status(401));
    expect(expired, isTrue);
    expect(api.token, isNull);
    await repo.sms(demoPhone);
    await expectLater(repo.login(demoPhone, '0000'), status(400));
    api.token = await repo.login(demoPhone, demoCode);
    await expectLater(repo.profile('unknown'), status(404));
    await expectLater(repo.send('u1', '  '), status(400));
    final result = await repo.publish('听歌', '');
    expect((await repo.match(result.id)).status, 'waiting');
    await repo.cancel(result.id);
    expect((await repo.match(result.id)).status, 'cancelled');
  });
}
