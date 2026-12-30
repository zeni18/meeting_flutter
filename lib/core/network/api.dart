import 'package:dio/dio.dart';

import '../../shared/models.dart';
import 'mock_server.dart';

const appApiPrefix = '/api/v1';
const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
const apiBase = String.fromEnvironment('API_BASE_URL');

class ApiClient {
  final bool isMock;
  ApiClient({bool mock = useMock, String base = apiBase, MockServer? server})
    : isMock = mock {
    if (!mock &&
        (!base.startsWith('https://') ||
            Uri.tryParse(base)?.host.isEmpty != false)) {
      throw ArgumentError('API_BASE_URL must be an HTTPS origin');
    }
    dio = Dio(
      BaseOptions(
        baseUrl: mock ? 'https://mock.invalid' : base,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) {
          if (token != null &&
              !r.path.startsWith('$appApiPrefix/auth/sms') &&
              !r.path.startsWith('$appApiPrefix/auth/login')) {
            r.headers['Authorization'] = 'Bearer $token';
          }
          h.next(r);
        },
      ),
    );
    if (mock) dio.interceptors.add(server ?? MockServer(seedInbox: true));
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (e, h) {
          if (e.response?.statusCode == 401 &&
              token != null &&
              e.requestOptions.headers['Authorization'] == 'Bearer $token') {
            token = null;
            onExpired?.call();
          }
          h.next(e);
        },
      ),
    );
  }
  late final Dio dio;
  String? token;
  void Function()? onExpired;
  Future<Json> request(
    String method,
    String path, {
    Json? data,
    Json? query,
  }) async {
    final response = await dio.request<Json>(
      '$appApiPrefix$path',
      options: Options(method: method),
      data: data,
      queryParameters: query,
    );
    return response.data!;
  }
}

String errorText(Object? e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Json && data['message'] is String) return data['message'];
    return '网络连接失败，请稍后重试';
  }
  return '加载失败，请稍后再试';
}
