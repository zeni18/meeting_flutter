import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercise the real browser session, including cookie rotation and CSRF.
Future<void> loginOperator(Dio admin) async {
  final jar = <String, String>{};
  admin.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (jar.isNotEmpty) {
          options.headers['Cookie'] = jar.entries
              .map((e) => '${e.key}=${e.value}')
              .join('; ');
          options.headers['X-XSRF-TOKEN'] = Uri.decodeComponent(
            jar['XSRF-TOKEN']!,
          );
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        for (final header in response.headers['set-cookie'] ?? <String>[]) {
          final cookie = Cookie.fromSetCookieValue(header);
          jar[cookie.name] = cookie.value;
        }
        handler.next(response);
      },
    ),
  );
  await admin.get<String>(
    '/admin/login',
    options: Options(responseType: ResponseType.plain),
  );
  expect(jar.keys, contains('XSRF-TOKEN'));
  final secret =
      Platform.environment['PREVIEW_ADMIN_PASSWORD'] ??
      (await File(
        'server/storage/framework/preview-admin.key',
      ).readAsString()).trim();
  final login = await admin.post('/admin/login', data: {'password': secret});
  expect(login.data['ok'], isTrue);
}
