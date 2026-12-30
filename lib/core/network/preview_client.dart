import 'dart:math';

import 'package:dio/dio.dart';

import '../../shared/models.dart';
import '../storage/local_store.dart';
import 'api.dart' show appApiPrefix;

/// Local demo synchronization has a device credential separate from mock login.
class PreviewClient {
  PreviewClient(String origin, this._session)
    : _dio = Dio(
        BaseOptions(
          baseUrl: origin,
          headers: {'Accept': 'application/json'},
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 5),
          followRedirects: false,
        ),
      );

  final Dio _dio;
  final LocalStore? _session;
  String? _token;
  static const _prefix = '$appApiPrefix/preview';

  Future<Options>? _pending;
  Future<Options> _credentials() =>
      _pending ??= _authorize().whenComplete(() => _pending = null);

  Future<Options> _authorize() async {
    _token ??= await _session?.readToken();
    if (_token == null) {
      final res = await _dio.post<Json>(
        '$_prefix/sessions',
        data: <String, dynamic>{},
      );
      _token = res.data!['accessToken'] as String;
      await _session?.saveToken(_token);
    }
    return Options(headers: {'Authorization': 'Bearer $_token'});
  }

  Future<List<Json>> records() async {
    try {
      final res = await _dio.get<Json>(
        '$_prefix/records',
        options: await _credentials(),
      );
      return (res.data!['rows'] as List).cast<Json>();
    } on DioException catch (e) {
      // A changed local Laravel app key invalidates the previous device capability.
      if (e.response?.statusCode == 401) {
        _token = null;
        await _session?.saveToken(null);
      }
      rethrow;
    }
  }

  Future<void> submit(List<Json> rows) async {
    await _dio.post<Json>(
      '$_prefix/records',
      options: await _credentials(),
      data: {'rows': rows},
    );
  }

  Future<Json> get(String path) async {
    final response = await _dio.get<Json>(
      '$appApiPrefix$path',
      options: await _credentials(),
    );
    return response.data!;
  }

  // Keep the original key when a timed-out command is retried. Never create a
  // new device on a failed operation, as that would switch wallet owners.
  final _outstanding = <String, String>{};
  final _random = Random.secure();

  Future<Json> command(String path, Json data) async {
    final action = '$path:$data';
    final key = _outstanding.putIfAbsent(
      action,
      () => List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join(),
    );
    final credentials = await _credentials();
    try {
      final response = await _dio.post<Json>(
        '$appApiPrefix$path',
        options: Options(
          headers: {...?credentials.headers, 'Idempotency-Key': key},
        ),
        data: data,
      );
      _outstanding.remove(action);
      return response.data!;
    } on DioException catch (error) {
      final code = error.response?.statusCode;
      if (code != null && code >= 400 && code < 500) {
        _outstanding.remove(action);
      }
      rethrow;
    }
  }

  void close() => _dio.close(force: true);
}
