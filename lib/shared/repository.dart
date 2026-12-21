import '../core/network/api.dart';
import 'models.dart';

class VoiceRepository {
  VoiceRepository(this.api);
  final ApiClient api;
  Future<int> sms(String phone) async => (await api.request(
    'POST',
    '/auth/sms',
    data: {'phone': phone},
  ))['retryAfterSeconds'];
  Future<String> login(String phone, String code) async => (await api.request(
    'POST',
    '/auth/login',
    data: {'phone': phone, 'code': code},
  ))['accessToken'];
  Future<void> logout() async {
    await api.request('DELETE', '/auth/session');
  }

  Future<Profile> me() async =>
      Profile.fromJson(await api.request('GET', '/me'));
  Future<List<T>> _list<T>(
    String path,
    T Function(Json) parse, {
    Json? query,
  }) async {
    final data = await api.request('GET', path, query: query);
    return (data['items'] as List).cast<Json>().map(parse).toList();
  }

  Future<List<Profile>> profiles(String q) =>
      _list('/profiles', Profile.fromJson, query: q.isEmpty ? null : {'q': q});
  Future<Profile> profile(String id) async => Profile.fromJson(
    await api.request('GET', '/profiles/${Uri.encodeComponent(id)}'),
  );
  Future<List<Lounge>> rooms() => _list('/rooms', Lounge.fromJson);
  Future<List<Moment>> moments() => _list('/moments', Moment.fromJson);
  Future<List<Conversation>> conversations() =>
      _list('/conversations', Conversation.fromJson);
  String _thread(String id) =>
      '/conversations/${Uri.encodeComponent(id)}/messages';
  Future<List<Message>> messages(String id) =>
      _list(_thread(id), Message.fromJson);
  Future<Message> send(String id, String text) async => Message.fromJson(
    await api.request('POST', _thread(id), data: {'text': text}),
  );
  Future<MatchResult> publish(String type, String requirement) async =>
      MatchResult.fromJson(
        await api.request(
          'POST',
          '/matches',
          data: {'type': type, 'requirement': requirement},
        ),
      );
  Future<MatchResult> match(String id) async => MatchResult.fromJson(
    await api.request('GET', '/matches/${Uri.encodeComponent(id)}'),
  );
  Future<void> cancel(String id) async {
    await api.request('DELETE', '/matches/${Uri.encodeComponent(id)}');
  }
}
