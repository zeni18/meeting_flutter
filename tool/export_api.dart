import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:metting_flutter/core/network/api.dart';
import 'package:metting_flutter/core/network/mock_server.dart';
import 'package:metting_flutter/shared/models.dart';
import 'package:metting_flutter/shared/repository.dart';

const text = {'type': 'string'};
const date = {'type': 'string', 'format': 'date-time'};
const number = {'type': 'integer', 'minimum': 0};
const boolean = {'type': 'boolean'};
Json object(Json fields) => {
  'type': 'object',
  'properties': fields,
  'required': fields.keys.toList(),
};
Json schema(String name) => {r'$ref': '#/components/schemas/$name'};
Json array(Json item) => {'type': 'array', 'items': item};
Json page(String name) => object({'items': array(schema(name))});
final phone = {...text, 'pattern': r'^1[0-9]{10}$'};
final models = {
  'SmsRequest': object({'phone': phone}),
  'SmsResult': object({
    'retryAfterSeconds': {...number, 'minimum': 1},
  }),
  'LoginRequest': object({
    'phone': phone,
    'code': {...text, 'pattern': r'^[0-9]{6}$'},
  }),
  'Session': object({'accessToken': text}),
  'Ok': object({'ok': boolean}),
  'Profile': object({
    'id': text,
    'name': text,
    'avatar': {...number, 'description': '本版头像插画编号'},
    'bio': text,
    'tags': array(text),
    'online': boolean,
    'coinsPerMinute': {...number, 'description': '每分钟参考金币数，本版不扣费'},
    'age': number,
    'gender': {
      ...text,
      'enum': ['女生', '男生'],
    },
    'role': {
      ...text,
      'enum': ['消费用户', '陪伴师'],
    },
    'city': text,
    'tone': text,
    'skills': array(text),
    'verified': boolean,
    'newcomer': boolean,
    'nearby': boolean,
    'voiceUrl': {
      ...text,
      'description': '线上使用 HTTPS 音频地址，无录音传空串。asset: 仅用于 Mock',
    },
  }),
  'Profiles': page('Profile'),
  'Room': object({
    'id': text,
    'title': text,
    'avatar': number,
    'category': text,
    'popularity': number,
    'participants': number,
    'playing': boolean,
    'favorite': boolean,
    'friends': boolean,
    'owned': boolean,
  }),
  'Rooms': page('Room'),
  'Moment': object({
    'id': text,
    'author': schema('Profile'),
    'text': text,
    'createdAt': date,
  }),
  'Moments': page('Moment'),
  'NewMessage': object({
    'text': {...text, 'minLength': 1, 'maxLength': 500},
  }),
  'Message': object({
    'id': text,
    'text': text,
    'senderId': text,
    'sentAt': date,
  }),
  'Messages': page('Message'),
  'Conversation': object({
    'peer': schema('Profile'),
    'lastMessage': schema('Message'),
  }),
  'Conversations': page('Conversation'),
  'NewMatch': object({
    'type': {
      ...text,
      'enum': ['聊天', '听歌'],
    },
    'requirement': {...text, 'maxLength': 100},
  }),
  'Match': object({
    'id': text,
    'status': {
      ...text,
      'enum': ['waiting', 'ready', 'cancelled'],
    },
    'candidates': array(schema('Profile')),
  }),
  'Error': object({'code': text, 'message': text}),
};

/// Execute the same repository as the UI. Only the in-process mock is allowed.
Future<Json> buildContract() async {
  final api = ApiClient(mock: true, server: MockServer(latency: Duration.zero));
  final repo = VoiceRepository(api);
  final paths = <String, Json>{};
  late Response captured;
  api.dio.interceptors.add(
    InterceptorsWrapper(
      onResponse: (r, h) {
        captured = r;
        h.next(r);
      },
    ),
  );
  Json content(String type, Object? example) => {
    'application/json': {'schema': schema(type), 'example': example},
  };
  void add(
    String op,
    String title,
    String response, {
    String? input,
    String? pathParam,
    bool public = false,
  }) {
    final r = captured.requestOptions;
    final segments = r.uri.pathSegments.toList();
    final params = <Json>[];
    if (pathParam != null) {
      final i = segments.indexOf(pathParam);
      if (i < 0) throw StateError('Missing id for $op');
      segments[i] = '{id}';
      params.add({
        'name': 'id',
        'in': 'path',
        'required': true,
        'schema': text,
        'example': pathParam,
      });
    }
    if (r.queryParameters.containsKey('q')) {
      params.add({
        'name': 'q',
        'in': 'query',
        'required': false,
        'schema': {...text, 'maxLength': 30},
        'example': r.queryParameters['q'],
      });
    }
    final route = '/${segments.join('/')}';
    final data = jsonDecode(
      jsonEncode(captured.data),
      reviver: (k, v) =>
          k == 'sentAt' || k == 'createdAt' ? '2026-01-01T12:00:00Z' : v,
    );
    (paths[route] ??= {})[r.method.toLowerCase()] = {
      'operationId': op,
      'summary': title,
      'tags': [segments[1]],
      if (public) 'security': <Json>[],
      if (params.isNotEmpty) 'parameters': params,
      if (input != null)
        'requestBody': {'required': true, 'content': content(input, r.data)},
      'responses': {
        '200': {'description': '成功', 'content': content(response, data)},
        if (input != null || params.isNotEmpty)
          '400': {
            'description': '参数错误或验证码无效',
            'content': content(
              'Error',
              op == 'login'
                  ? {'code': 'INVALID_CODE', 'message': '请先获取验证码并检查输入'}
                  : {'code': 'INVALID_ARGUMENT', 'message': '请检查填写内容'},
            ),
          },
        if (!public)
          '401': {
            'description': '登录失效',
            'content': content('Error', {
              'code': 'UNAUTHORIZED',
              'message': '请重新登录',
            }),
          },
        if (pathParam != null)
          '404': {
            'description': '资源不存在',
            'content': content('Error', {
              'code': 'NOT_FOUND',
              'message': '内容不存在或已失效',
            }),
          },
        'default': {
          'description': '其他业务或服务错误',
          'content': content('Error', {
            'code': 'SERVICE_UNAVAILABLE',
            'message': '服务暂时不可用',
          }),
        },
      },
    };
  }

  try {
    await repo.sms(demoPhone);
    add('sendSms', '获取登录验证码', 'SmsResult', input: 'SmsRequest', public: true);
    api.token = await repo.login(demoPhone, demoCode);
    add('login', '验证码登录', 'Session', input: 'LoginRequest', public: true);
    await repo.me();
    add('getMe', '当前用户资料', 'Profile');
    final users = await repo.profiles('听歌');
    add('findProfiles', '推荐或搜索用户', 'Profiles');
    final id = users.first.id;
    await repo.profile(id);
    add('getProfile', '查看用户主页', 'Profile', pathParam: id);
    await repo.rooms();
    add('listRooms', '房间大厅', 'Rooms');
    await repo.moments();
    add('listMoments', '动态广场', 'Moments');
    await repo.send(id, '一起听歌吗？');
    add('sendMessage', '发送私聊文字', 'Message', pathParam: id, input: 'NewMessage');
    await repo.messages(id);
    add('listMessages', '按时间正序查看消息', 'Messages', pathParam: id);
    await repo.conversations();
    add('listConversations', '按最新消息倒序查看会话', 'Conversations');
    final ticket = await repo.publish('听歌', '一起分享歌单');
    add('publishMatch', '发布陪伴需求', 'Match', input: 'NewMatch');
    await repo.match(ticket.id);
    await repo.match(ticket.id);
    add('getMatch', '查询匹配状态与候选人', 'Match', pathParam: ticket.id);
    final second = await repo.publish('聊天', '');
    await repo.cancel(second.id);
    add('cancelMatch', '取消匹配', 'Ok', pathParam: second.id);
    await repo.logout();
    add('logout', '退出当前会话', 'Ok');
  } finally {
    api.dio.close();
  }
  return {
    'openapi': '3.0.3',
    'info': {
      'title': '花选 Flutter 首版接口',
      'version': '0.2.0',
      'description': '由 Flutter 客户端的 Mock 请求与响应生成，时间值已固定。演示号码、验证码、令牌与本地音频仅供示例。',
    },
    'servers': [
      {'url': 'https://api.example.invalid', 'description': '占位地址，联调时替换'},
    ],
    'security': [
      {'bearerAuth': <String>[]},
    ],
    'paths': paths,
    'components': {
      'securitySchemes': {
        'bearerAuth': {'type': 'http', 'scheme': 'bearer'},
      },
      'schemas': models,
    },
  };
}

Future<void> main() async {
  final api = await buildContract();
  await File('docs/openapi.json')
      .writeAsString('${const JsonEncoder.withIndent("  ").convert(api)}\n');
}
