import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:metting_flutter/core/network/api.dart';
import 'package:metting_flutter/core/network/mock_server.dart';
import 'package:metting_flutter/shared/models.dart';
import 'package:metting_flutter/shared/repository.dart';

part 'contract_extensions.dart';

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
// Keys are the public operationIds. SQL names resolve to PREPARE in docs/backend/queries.sql.
const bindings = {
  'sendSms': ('同一手机号在冷却期内重复请求返回 429。仅返回重发等待秒数。', ['send_sms']),
  'login': (
    '一次性校验短信码并签发新会话。成功后客户端调用 getMe。',
    ['lock_sms', 'verify_sms', 'login'],
  ),
  'logout': ('仅撤销本次 Bearer 会话。', ['logout']),
  'getMe': ('根据当前会话取本人的完整资料。', ['get_profile']),
  'findProfiles': ('排除本人，按昵称、ID、标签忽略大小写匹配子串。六组筛选由客户端处理。', ['find_profiles']),
  'getProfile': ('按公开用户 ID 获取资料。', ['get_profile']),
  'listRooms': ('按推荐顺序返回未关闭房间。收藏、好友在玩与房主标志相对于当前用户。', ['list_rooms']),
  'listMoments': ('已发布动态按创建时间倒序，附带作者资料。', ['list_moments']),
  'listConversations': (
    '仅返回本人可见的会话。扩展版置顶优先，其次按最新可见消息倒序。',
    ['list_conversations'],
  ),
  'listMessages': ('按发送时间升序返回本人和对方的消息。无历史返回空数组。', ['list_messages']),
  'sendMessage': (
    '已联调 Mock 文字。扩展版附件只接收本人已完成的 mediaId，禁止本机路径。首条消息与会话同事务写入。',
    ['ensure_thread', 'send_message', 'send_media'],
  ),
  'publishMatch': ('创建等待中的匹配任务。服务端负责候选计算和超时。', ['publish_match']),
  'getMatch': ('仅任务所有者可读取。查询不改变状态，ready 时可能无人匹配。', ['get_match']),
  'cancelMatch': (
    '仅任务所有者可取消，重复取消成功。已取消任务不能变回 ready。',
    ['cancel_match', 'clear_candidates'],
  ),
};
final publicId = {...text, 'pattern': r'^[A-Za-z0-9_-]{1,64}$'};
final models = {
  'SmsRequest': object({'phone': phone}),
  'SmsResult': object({
    'retryAfterSeconds': {...number, 'minimum': 1},
  }),
  'LoginRequest': object({
    'phone': phone,
    'code': {...text, 'pattern': r'^[0-9]{4}$'},
  }),
  'Session': object({'accessToken': text}),
  'Ok': object({'ok': boolean}),
  'Profile': object({
    'id': publicId,
    'name': {...text, 'minLength': 1, 'maxLength': 48},
    'avatar': {
      ...number,
      'minimum': 1,
      'maximum': 7,
      'description': '本版头像插画编号',
    },
    'bio': {...text, 'maxLength': 500},
    'tags': array({...text, 'maxLength': 40}),
    'online': boolean,
    'coinsPerMinute': {...number, 'description': '每分钟参考金币数，本版不扣费'},
    'age': {...number, 'maximum': 150},
    'gender': {
      ...text,
      'enum': ['女生', '男生'],
    },
    'role': {
      ...text,
      'enum': ['消费用户', '陪伴师'],
    },
    'city': {...text, 'maxLength': 64},
    'tone': {...text, 'maxLength': 32},
    'skills': array({...text, 'maxLength': 40}),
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
    'id': publicId,
    'title': {...text, 'minLength': 1, 'maxLength': 80},
    'avatar': {...number, 'minimum': 1, 'maximum': 7},
    'category': {...text, 'maxLength': 40},
    'popularity': number,
    'participants': number,
    'playing': boolean,
    'favorite': boolean,
    'friends': boolean,
    'owned': boolean,
  }),
  'Rooms': page('Room'),
  'Moment': object({
    'id': publicId,
    'author': schema('Profile'),
    'text': text,
    'createdAt': date,
  }),
  'Moments': page('Moment'),
  'NewMessage': object({
    'text': {...text, 'minLength': 1, 'maxLength': 500},
  }),
  'Message': object({
    'id': publicId,
    'text': text,
    'senderId': publicId,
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
    'id': publicId,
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
        'schema': publicId,
        'description': segments[1] == 'matches' ? '匹配任务 ID' : '对方用户 ID',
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
      'x-stage': 'flutter',
      'summary': title,
      'description': bindings[op]!.$1,
      'x-sql-statements': bindings[op]!.$2,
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
        if (public)
          '429': {
            'description': '请求频率过高',
            'content': content('Error', {
              'code': 'RATE_LIMITED',
              'message': '请稍后重试',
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
  final schemas = <String, Json>{...models};
  extendContract(paths, schemas);
  return {
    'openapi': '3.0.3',
    'info': {
      'title': '花选 Flutter 服务端设计',
      'version': '0.3.0',
      'description':
          'x-stage 区分 Flutter 基础请求、仅 Mock 删除和建议接口。媒体、资金与实时能力尚未联调。所有地址与凭据均为示例。',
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
        'providerSignature': {
          'type': 'apiKey',
          'in': 'header',
          'name': 'X-Provider-Signature',
        },
      },
      'schemas': schemas,
    },
  };
}

Future<void> main() async {
  final api = await buildContract();
  await File('docs/openapi.json')
      .writeAsString('${const JsonEncoder.withIndent("  ").convert(api)}\n');
}
