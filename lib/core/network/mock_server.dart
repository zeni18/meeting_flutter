import 'package:dio/dio.dart';

import '../../shared/models.dart';

const demoPhone = '13800000000';
const demoCode = '1234';
const _token = 'local-demo-only';
Json _person(
  int index,
  String name,
  String bio,
  List<String> tags,
  int price, {
  bool online = true,
}) => {
  'id': 'u$index',
  'name': name,
  'avatar': index,
  'bio': bio,
  'tags': tags,
  'online': online,
  'age': [28, 27, 32, 23, 36, 29, 26][index - 1],
  'gender': index == 5 || index == 7 ? '男生' : '女生',
  'role': index >= 6 ? '消费用户' : '陪伴师',
  'city': ['', '湖南', '四川', '浙江', '江苏', '北京', '上海'][index - 1],
  'tone': ['少御音', '少女音', '御姐音', '萝莉音', '少妈音', '温御音', '御妈音'][index - 1],
  'skills': <List<String>>[
    [],
    ['私密树洞', '睡前晚安'],
    ['王者荣耀', '情感疗愈'],
    ['和平精英', '金铲铲之战'],
    ['全能点唱'],
    ['闲聊扩列'],
    [],
  ][index - 1],
  'verified': index <= 4,
  'newcomer': index == 2 || index == 4,
  'nearby': index == 3 || index == 5,
  'coinsPerMinute': price,
  'voiceUrl': 'asset:assets/audio/$index.wav',
};

final _people = [
  _person(1, '小满', '你好呀，今晚想聊点什么？', ['温柔', '聊天'], 60),
  _person(2, '南音', '来听歌吧，分享一下你的歌单。', ['治愈', '听歌'], 59),
  _person(3, '晚星', '还没睡吗？一起聊聊天吧。', ['知性', '聊天'], 30),
  _person(4, '可可', '今天有什么开心的事吗？', ['元气', '聊天'], 26),
  _person(5, '青禾', '戴上耳机，陪你听听雨声。', ['轻声', '听歌'], 52),
  _person(6, '阿梨', '一起聊聊最近喜欢的电影吧。', ['甜美', '聊天'], 4, online: false),
];
final _me = _person(7, '听风的人', '想听听你的故事。', ['听歌', '聊天'], 0)..['voiceUrl'] = '';

final _rooms = <Json>[
  for (final (i, name) in [
    '云朵电台',
    '王者荣耀',
    '今夜开黑',
    '一起打球吧',
    '晚风点歌台',
    '水果派对',
    '树洞茶话会',
    '听海',
  ].indexed)
    {
      'id': 'room${i + 1}',
      'title': name,
      'avatar': i % 6 + 1,
      'category': [
        '一起聊天',
        '一起玩游戏',
        '方块大师',
        '桌球',
        '一起K歌',
        '合成大西瓜',
        '一起聊天',
        '一起K歌',
      ][i],
      'popularity': [63000, 5000, 0, 1000, 129000, 3000, 500, 1600][i],
      'participants': [19, 11, 9, 8, 7, 7, 6, 5][i],
      'playing': [2, 3, 5].contains(i),
      'friends': i == 4,
      'favorite': i == 1,
      'owned': i == 7,
    },
];

// Leave u2 without a thread so the first-contact screen is reachable.
const demoInbox = {
  'u1': '那就说好了，晚上八点见！',
  'u3': '早上好呀',
  'u4': '你那边的海也这么蓝吗？',
  'u5': '今天有空一起听歌吗？',
  'u6': '我刚更新了动态，去看看吧。',
};

class MockServer extends Interceptor {
  MockServer({
    this.latency = const Duration(milliseconds: 180),
    bool seedInbox = false,
  }) {
    if (seedInbox) {
      final time = DateTime.now().toUtc();
      for (final (i, entry) in demoInbox.entries.indexed) {
        final id = entry.key;
        final last = time.subtract(Duration(minutes: 8 + i * 29));
        _threads[id] = [
          if (id == 'u4') ...[
            {
              ..._message(id, '今天去看海了，给你看看'),
              'sentAt': last
                  .subtract(const Duration(minutes: 3))
                  .toIso8601String(),
            },
            {
              ..._message(id, '[图片]'),
              'type': 'image',
              'mediaUrl': 'asset:assets/ui/room_ocean.png',
              'sentAt': last
                  .subtract(const Duration(minutes: 2))
                  .toIso8601String(),
            },
            {
              ..._message(_me['id'], '好漂亮！海边风大吗？'),
              'sentAt': last
                  .subtract(const Duration(minutes: 1))
                  .toIso8601String(),
            },
            {
              ..._message(id, '[语音]'),
              'type': 'voice',
              'mediaUrl': 'asset:assets/audio/4.wav',
              'durationSeconds': 3,
              'sentAt': last.toIso8601String(),
            },
          ],
          if (id == 'u1')
            for (final (minutes, sender, text) in [
              (12, id, '今天想听什么歌？'),
              (11, _me['id'], '想听你上次唱的那首民谣'),
              (10, id, '好呀，我刚好练了新的版本 😊'),
              (2, _me['id'], '今晚有空吗？'),
              (1, id, '八点左右可以，你呢？'),
              (1, _me['id'], '可以，到时候我来找你'),
            ])
              {
                ..._message(sender, text),
                'sentAt': last
                    .subtract(Duration(minutes: minutes))
                    .toIso8601String(),
              },
          {
            'id': 'welcome-$id',
            'senderId': id,
            'text': entry.value,
            'sentAt': last.toIso8601String(),
          },
        ];
      }
    }
  }
  final Duration latency;
  final Map<String, List<Json>> _threads = {};
  final Map<String, Json> _matches = {};
  int _seq = 0;
  bool _sent = false;
  String get _now => DateTime.now().toUtc().toIso8601String();
  Json _message(String sender, String text) => {
    'id': 'm${++_seq}',
    'senderId': sender,
    'text': text,
    'sentAt': _now,
  };

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final r = options;
    final h = handler;
    await Future<void>.delayed(latency);
    try {
      final body = dispatch(r);
      h.resolve(Response(requestOptions: r, statusCode: 200, data: body), true);
    } on MockError catch (e) {
      h.reject(
        DioException.badResponse(
          statusCode: e.status,
          requestOptions: r,
          response: Response(
            requestOptions: r,
            statusCode: e.status,
            data: {'code': e.code, 'message': e.message},
          ),
        ),
        true,
      );
    } catch (e, stack) {
      h.reject(DioException(requestOptions: r, error: e, stackTrace: stack));
    }
  }

  Json dispatch(RequestOptions r) {
    final body = r.data is Json ? r.data as Json : <String, dynamic>{};
    final path = r.uri.pathSegments;
    final method = r.method;
    String field(String key, int max, {bool empty = false}) {
      final v = body[key];
      if (v is! String ||
          v.trim().length > max ||
          (!empty && v.trim().isEmpty)) {
        throw invalid;
      }
      return v.trim();
    }

    if (method == 'POST' && r.uri.path == '/api/v1/auth/sms') {
      if (body['phone'] != demoPhone) throw invalid;
      _sent = true;
      return {'retryAfterSeconds': 60};
    }
    if (method == 'POST' && r.uri.path == '/api/v1/auth/login') {
      if (!_sent || body['phone'] != demoPhone || body['code'] != demoCode) {
        throw const MockError(400, 'INVALID_CODE', '请先获取验证码并检查输入');
      }
      _sent = false;
      return {'accessToken': _token};
    }
    if (r.headers['Authorization'] != 'Bearer $_token') {
      throw const MockError(401, 'UNAUTHORIZED', '请重新登录');
    }
    Json person(String id) =>
        _people.firstWhere((p) => p['id'] == id, orElse: () => throw missing);
    Json list(Iterable<Json> rows) => {'items': rows.toList()};
    switch ((method, path)) {
      case ('DELETE', ['api', 'v1', 'auth', 'session']):
        _matches.clear();
        return {'ok': true};
      case ('GET', ['api', 'v1', 'me']):
        return _me;
      case ('GET', ['api', 'v1', 'profiles']):
        final q = (r.queryParameters['q'] as String? ?? '')
            .trim()
            .toLowerCase();
        if (q.length > 30) throw invalid;
        return list(
          _people.where(
            (p) => [
              p['id'],
              p['name'],
              ...p['tags'] as List,
            ].any((v) => v.toString().toLowerCase().contains(q)),
          ),
        );
      case ('GET', ['api', 'v1', 'profiles', final id]):
        return person(id);
      case ('GET', ['api', 'v1', 'rooms']):
        return list(_rooms);
      case ('GET', ['api', 'v1', 'moments']):
        return list(
          [
            for (final i in [1, 4, 2, 0])
              {
                'id': 'p$i',
                'author': _people[i],
                'text': _people[i]['bio'],
                'createdAt': DateTime.now()
                    .toUtc()
                    .subtract(Duration(minutes: 12 * (i + 1)))
                    .toIso8601String(),
              },
            {
              'id': 'p5',
              'author': _people[1],
              'text': '海边的日落，想分享给你。',
              'createdAt': DateTime.now()
                  .toUtc()
                  .subtract(const Duration(days: 2))
                  .toIso8601String(),
            },
          ]..sort(
            (a, b) =>
                (b['createdAt'] as String).compareTo(a['createdAt'] as String),
          ),
        );
      case ('GET', ['api', 'v1', 'conversations']):
        final rows = [
          for (final e in _threads.entries)
            if (e.value.isNotEmpty)
              {'peer': person(e.key), 'lastMessage': e.value.last},
        ];
        rows.sort(
          (a, b) => (b['lastMessage']!['sentAt'] as String).compareTo(
            a['lastMessage']!['sentAt'] as String,
          ),
        );
        return list(rows);
      case ('GET', ['api', 'v1', 'conversations', final id, 'messages']):
        person(id);
        return list(_threads[id] ?? []);
      case ('DELETE', ['api', 'v1', 'conversations']):
        final ids = body['ids'];
        if (ids is! List<String>) throw invalid;
        for (final id in ids) {
          person(id);
        }
        for (final id in ids) {
          _threads.remove(id);
        }
        return {'ok': true};
      case (
        'DELETE',
        ['api', 'v1', 'conversations', final id, 'messages', final messageId],
      ):
        person(id);
        _threads[id]?.removeWhere((m) => m['id'] == messageId);
        return {'ok': true};
      case ('POST', ['api', 'v1', 'conversations', final id, 'messages']):
        person(id);
        final type = body['type'] ?? 'text';
        if (!const ['text', 'image', 'voice'].contains(type)) throw invalid;
        final duration = body['durationSeconds'];
        if (type == 'voice' &&
            (duration is! int || duration < 1 || duration > 60)) {
          throw invalid;
        }
        final message = type == 'text'
            ? _message(_me['id'], field('text', 500))
            : {
                ..._message(_me['id'], type == 'voice' ? '[语音]' : '[图片]'),
                'type': type,
                'mediaUrl': field('mediaUrl', 4096),
                if (type == 'voice') 'durationSeconds': duration,
              };
        (_threads[id] ??= []).add(message);
        return message;
      case ('POST', ['api', 'v1', 'matches']):
        final type = field('type', 10);
        if (!['聊天', '听歌'].contains(type)) throw invalid;
        field('requirement', 100, empty: true);
        final id = 'r${++_seq}';
        _matches[id] = {'type': type, 'polls': 0, 'cancelled': false};
        return {'id': id, 'status': 'waiting', 'candidates': <Json>[]};
      case ('GET', ['api', 'v1', 'matches', final id]):
        final entry = _matches[id] ?? (throw missing);
        final status = entry['cancelled'] == true
            ? 'cancelled'
            : ++entry['polls'] >= 2
            ? 'ready'
            : 'waiting';
        return {
          'id': id,
          'status': status,
          'candidates': status == 'ready'
              ? _people
                    .where(
                      (p) =>
                          p['online'] &&
                          (p['tags'] as List).contains(entry['type']),
                    )
                    .toList()
              : <Json>[],
        };
      case ('DELETE', ['api', 'v1', 'matches', final id]):
        final entry = _matches[id] ?? (throw missing);
        entry['cancelled'] = true;
        return {'ok': true};
      default:
        throw missing;
    }
  }
}

class MockError implements Exception {
  const MockError(this.status, this.code, this.message);
  final int status;
  final String code, message;
}

const invalid = MockError(400, 'INVALID_ARGUMENT', '请检查填写内容');
const missing = MockError(404, 'NOT_FOUND', '内容不存在或已失效');
