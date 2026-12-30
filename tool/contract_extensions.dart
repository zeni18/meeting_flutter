part of 'export_api.dart';

// Design-only resources share the existing /api/v1 shapes. Never issue network calls here.
void extendContract(Map<String, Json> paths, Map<String, Json> models) {
  Json choice(String names) => {...text, 'enum': names.split(' ')};
  Json str(int max, [int min = 1]) => {
    ...text,
    'minLength': min,
    'maxLength': max,
  };
  Json range(int low, int high) => {...number, 'minimum': low, 'maximum': high};
  Json ids(int max, [int min = 0]) => {
    ...array(publicId),
    'minItems': min,
    'maxItems': max,
    'uniqueItems': true,
  };
  Json body(Json required, [Json optional = const {}]) => {
    'type': 'object',
    if (required.isNotEmpty) 'required': required.keys.toList(),
    'properties': {...required, ...optional},
    'additionalProperties': false,
  };
  const address = {'type': 'string', 'format': 'uri', 'pattern': '^https://'};
  final id = publicId, ok = schema('Ok');
  final cursor = {'cursor': str(256), 'limit': range(1, 100)};
  Json listOf(Json item) =>
      body({'items': array(item)}, {'nextCursor': str(256)});
  void optionalFields(String name, Json extra) {
    final old = models[name]!;
    models[name] = {
      ...old,
      'properties': {...old['properties'] as Map, ...extra},
    };
  }

  optionalFields('Message', {
    'type': choice('text image voice'),
    'mediaId': id,
    'mediaUrl': address,
    'durationSeconds': range(1, 60),
  });
  optionalFields('Conversation', {
    'unreadCount': number,
    'pinned': boolean,
    'alias': str(20, 0),
  });
  optionalFields('Moment', {
    'mediaIds': ids(9),
    'topicIds': ids(5),
    'liked': boolean,
    'likeCount': number,
  });
  models['NewMessage'] = body({'text': str(500)}, {'clientId': id});
  models['MediaMessage'] = body({
    'type': choice('image voice'),
    'mediaId': id,
    'clientId': id,
  });
  final send = paths['$appApiPrefix/conversations/{id}/messages']!['post'];
  send['requestBody']['content']['application/json']['schema'] =
      <String, dynamic>{
        'oneOf': [schema('NewMessage'), schema('MediaMessage')],
      };
  send['x-media-example'] = {
    'type': 'voice',
    'mediaId': 'media1',
    'clientId': 'msg1',
  };
  final baseTables = {
    'sendSms': 'sms_challenges',
    'login': 'accounts sms_challenges auth_sessions',
    'logout': 'auth_sessions',
    'getMe': 'profiles profile_labels',
    'findProfiles': 'profiles profile_labels',
    'getProfile': 'profiles profile_labels',
    'listRooms': 'rooms room_presence room_favorites follows',
    'listMoments': 'moments profiles moment_media moment_topics moment_likes',
    'listConversations': 'conversations messages conversation_state hidden_messages contact_settings',
    'listMessages': 'messages hidden_messages conversation_state media_assets',
    'sendMessage': 'conversations messages media_assets contact_settings',
    'publishMatch': 'match_requests',
    'getMatch': 'match_requests match_candidates',
    'cancelMatch': 'match_requests match_candidates',
  };
  for (final verbs in paths.values) {
    for (final op in verbs.values) {
      op['x-tables'] = baseTables[op['operationId']]!.split(' ');
    }
  }
  Json content(Json shape) => {
    'application/json': {'schema': shape},
  };
  Json error(String title) => {
    'description': title,
    'content': content(schema('Error')),
  };
  void add(
    String method,
    String path,
    String op,
    String title,
    String tables,
    Json result, {
    Json? input,
    Json? query,
    String? sql,
    String? note,
    bool anonymous = false,
    bool payment = false,
    bool retry = false,
    bool mock = false,
  }) {
    final parameters = <Json>[
      for (final m in RegExp(r'\{(\w+)\}').allMatches(path))
        {
          'in': 'path',
          'name': m[1],
          'required': true,
          'schema': m[1] == 'seat' ? range(0, 8) : id,
        },
      for (final e in (query ?? <String, dynamic>{}).entries)
        {
          'in': 'query',
          'name': e.key,
          'schema': e.value,
          if (e.key == 'q') 'required': true,
        },
      if (retry)
        {
          'in': 'header',
          'name': 'Idempotency-Key',
          'required': true,
          'schema': id,
          'description': '同一用户同一操作重试沿用原值，异参复用返回 409。',
        },
    ];
    final prefix = payment ? '/api/callback' : appApiPrefix;
    final verbs = paths.putIfAbsent('$prefix$path', () => <String, dynamic>{});
    if (verbs.containsKey(method)) throw StateError('Duplicate $method $path');
    verbs[method] = <String, dynamic>{
      'operationId': op,
      'summary': title,
      'tags': [path.split('/')[1]],
      'x-stage': mock ? 'mock' : 'proposed',
      'x-tables': [...tables.split(' '), if (retry) 'request_keys'],
      if (sql != null) 'x-sql-statements': sql.split(' '),
      'description': ?note,
      if (anonymous) 'security': <Json>[],
      if (payment)
        'security': [
          {'providerSignature': <String>[]},
        ],
      if (parameters.isNotEmpty) 'parameters': parameters,
      if (input != null)
        'requestBody': {'required': true, 'content': content(input)},
      'responses': <String, dynamic>{
        '200': {'description': '成功', 'content': content(result)},
        '400': error('参数、类型或状态值无效'),
        '401': error('凭据或签名无效'),
        '403': error('权限不足或关系受限'),
        '404': error('目标不存在或不可见'),
        '409': error('版本或状态冲突、重复请求不一致、可用余额不足'),
        '429': error('请求过于频繁'),
        'default': error('其他业务或服务错误'),
      },
    };
  }

  final secret = {...str(128, 8), 'format': 'password', 'writeOnly': true};
  add(
    'post',
    '/auth/password',
    'passwordLogin',
    '密码登录',
    'accounts password_credentials auth_sessions',
    schema('Session'),
    anonymous: true,
    input: body({'phone': phone, 'password': secret}),
  );
  add(
    'post',
    '/auth/register',
    'register',
    '短信验证并注册',
    'accounts sms_challenges profiles password_credentials auth_sessions wallets',
    schema('Session'),
    anonymous: true,
    input: body(
      {
        'phone': phone,
        'code': {...text, 'pattern': r'^[0-9]{4}$'},
        'name': str(48),
        'age': range(0, 150),
        'gender': choice('女生 男生'),
      },
      {'password': secret},
    ),
  );
  add(
    'post',
    '/auth/reset',
    'resetPassword',
    '短信验证重设密码并撤销历史登录',
    'accounts sms_challenges password_credentials auth_sessions',
    ok,
    anonymous: true,
    input: body({
      'phone': phone,
      'code': {...text, 'pattern': r'^[0-9]{4}$'},
      'newPassword': secret,
    }),
  );
  add(
    'patch',
    '/me',
    'editProfile',
    '编辑本人资料',
    'profiles profile_labels',
    schema('Profile'),
    input: {
      ...body({}, {
        'name': str(48),
        'bio': str(500, 0),
        'city': str(64, 0),
        'tags': array(str(40)),
      }),
      'minProperties': 1,
    },
  );
  final mediaKind = choice('image voice video');
  final purpose = choice('chat profile note report moment reply');
  models['Media'] = body(
    {
      'id': id,
      'kind': mediaKind,
      'status': choice('pending ready rejected expired'),
    },
    {'url': address, 'expiresAt': date, 'durationMs': number},
  );
  add(
    'post',
    '/media',
    'prepareUpload',
    '申请限时上传地址',
    'media_assets',
    body({'mediaId': id, 'putUrl': address, 'expiresAt': date}),
    input: body({
      'kind': mediaKind,
      'purpose': purpose,
      'mime': str(100),
      'bytes': range(1, 104857600),
    }),
  );
  add(
    'post',
    '/media/{id}/complete',
    'completeUpload',
    '检查对象并确认上传',
    'media_assets',
    schema('Media'),
    note: '校验归属、实际大小、格式和时长。审核未完成时返回 pending。',
  );
  add(
    'get',
    '/media/{id}',
    'getMedia',
    '按用途鉴权后刷新访问地址',
    'media_assets messages profile_media moment_media',
    schema('Media'),
  );
  final showcase = body(
    {
      'photos': ids(9),
      'badges': array(
        body({
          'key': id,
          'kind': choice('frame badge title'),
          'label': str(40),
          'imageUrl': address,
        }),
      ),
    },
    {'avatarId': id, 'voiceId': id},
  );
  add(
    'get',
    '/profiles/{id}/showcase',
    'showcase',
    '查看头像框、徽章、相册及语音',
    'profile_media profile_badges media_assets',
    showcase,
  );
  add(
    'put',
    '/me/showcase',
    'updateShowcase',
    '替换本人展示媒体',
    'profile_media media_assets',
    ok,
    input: body({'photos': ids(9)}, {'avatarId': id, 'voiceId': id}),
  );
  add(
    'get',
    '/discovery/profiles',
    'discoverProfiles',
    '按条件筛选陪伴用户',
    'profiles profile_labels',
    listOf(schema('Profile')),
    query: {
      ...cursor,
      'tab': choice('精选 活跃 新人 附近'),
      'gender': choice('女生 男生'),
      'role': choice('消费用户 陪伴师'),
      'skill': str(40),
      'ageMin': number,
      'ageMax': number,
      'priceMin': number,
      'priceMax': number,
      'tone': str(32),
    },
  );
  for (final enable in [true, false]) {
    final verb = enable ? 'put' : 'delete';
    add(
      verb,
      '/profiles/{id}/follow',
      enable ? 'follow' : 'unfollow',
      enable ? '关注' : '取消关注',
      'follows',
      body({'following': boolean, 'mutual': boolean}),
    );
    add(
      verb,
      '/moments/{id}/like',
      enable ? 'likeMoment' : 'unlikeMoment',
      enable ? '点赞' : '取消点赞',
      'moment_likes moments',
      body({'liked': boolean, 'likeCount': number}),
    );
    add(
      verb,
      '/rooms/{id}/favorite',
      enable ? 'favoriteRoom' : 'unfavoriteRoom',
      enable ? '收藏房间' : '取消收藏',
      'room_favorites',
      body({'favorite': boolean}),
    );
  }
  add(
    'get',
    '/me/contacts',
    'contacts',
    '联系人及关注列表',
    'profiles follows relationships contact_settings',
    listOf(schema('Profile')),
    query: {...cursor, 'kind': choice('following followers friends blocked')},
  );
  add(
    'post',
    '/moments',
    'createMoment',
    '发布动态并送审',
    'moments moment_media moment_topics media_assets',
    body({'id': id, 'moderation': choice('pending approved rejected')}),
    input: body({'text': str(2000)}, {'mediaIds': ids(9), 'topicIds': ids(5)}),
    retry: true,
  );
  add('delete', '/moments/{id}', 'removeMoment', '移除本人动态', 'moments', ok);
  add(
    'get',
    '/square/highlights',
    'highlights',
    '广场头条及话题',
    'featured_moments topics moments',
    body({
      'topics': array(body({'id': id, 'name': str(40)})),
      'headlines': array(schema('Moment')),
    }),
  );
  add(
    'get',
    '/discovery/layout',
    'placements',
    '获取展示期内的运营位',
    'placements web_pages rooms',
    listOf(
      body({
        'id': id,
        'slot': id,
        'title': str(80),
        'imageUrl': address,
        'action': choice('page room'),
        'targetId': id,
        'position': number,
      }),
    ),
    query: {'slot': id},
  );
  add(
    'get',
    '/pages/{slug}',
    'getPage',
    'H5 页面入口配置',
    'web_pages',
    body({
      'url': address,
      'title': str(80),
      'presentation': choice('full sheet titleBar'),
      'revision': number,
    }),
    note: '仅允许已审核的 HTTPS 域名。sheet 高度为屏幕的 80%。禁止在 URL 拼接访问令牌。',
  );

  final state = body({'unreadCount': number, 'pinned': boolean});
  add(
    'put',
    '/conversations/{id}/read',
    'markRead',
    '推进本人已读游标',
    'conversation_state messages',
    state,
    input: body({'lastReadMessageId': id}),
    sql: 'mark_read',
  );
  add(
    'put',
    '/conversations/{id}/pin',
    'pinThread',
    '置顶或取消置顶',
    'conversation_state',
    state,
    input: body({'pinned': boolean}),
  );
  add(
    'delete',
    '/conversations',
    'hideThreads',
    '批量隐藏本人的会话历史',
    'conversation_state messages',
    ok,
    input: body({'ids': ids(100, 1)}),
    mock: true,
    sql: 'hide_threads',
    note: 'ids 为对方用户 ID，重复操作不影响对方。仅本地 Mock 物理删除模拟记录。',
  );
  add(
    'delete',
    '/conversations/{id}/messages/{messageId}',
    'hideMessage',
    '仅本人隐藏消息',
    'hidden_messages messages',
    ok,
    mock: true,
    sql: 'hide_message',
  );
  add(
    'get',
    '/conversations/{id}/search',
    'searchThread',
    '搜索本人可见文字消息',
    'messages hidden_messages conversation_state',
    listOf(schema('Message')),
    query: {'q': str(100), ...cursor},
  );
  final counts = body({
    'privateCount': number,
    'systemCount': number,
    'squareCount': number,
  });
  add(
    'get',
    '/me/unread',
    'getUnread',
    '分渠道查询未读数',
    'notifications messages conversation_state hidden_messages',
    counts,
    sql: 'unread_total',
  );
  add(
    'post',
    '/me/unread/clear',
    'clearUnread',
    '清除私聊及系统未读，保留广场',
    'notifications conversation_state messages',
    counts,
  );
  add(
    'get',
    '/notifications',
    'listNotifications',
    '拉取本人站内通知',
    'notifications',
    listOf(
      body({
        'id': id,
        'channel': choice('system square'),
        'text': str(500),
        'read': boolean,
        'createdAt': date,
      }),
    ),
    query: {...cursor, 'channel': choice('system square')},
  );
  add(
    'put',
    '/notifications/read',
    'readNotices',
    '按渠道标记已读',
    'notifications',
    ok,
    input: body({'channel': choice('system square'), 'throughId': id}),
  );
  add(
    'delete',
    '/notifications/{id}',
    'hideNotice',
    '移除本人通知',
    'notifications',
    ok,
  );
  final settings = body({
    for (final v
        in 'enabled gift constellation invitation effects sound vibrate'.split(
          ' ',
        ))
      v: boolean,
  });
  add(
    'get',
    '/me/notifications',
    'getSettings',
    '查询通知偏好',
    'notification_preferences',
    settings,
  );
  add(
    'put',
    '/me/notifications',
    'updateSettings',
    '保存通知偏好',
    'notification_preferences',
    settings,
    input: settings,
  );
  final note = body(
    {'alias': str(20, 0), 'description': str(200, 0)},
    {'photoId': id},
  );
  add(
    'get',
    '/contacts/{id}',
    'getContact',
    '查询私有备注及拉黑状态',
    'contact_settings',
    body({'note': note, 'blocked': boolean}),
  );
  add(
    'put',
    '/contacts/{id}/note',
    'setNote',
    '替换备注，省略照片即移除',
    'contact_settings media_assets',
    note,
    input: note,
  );
  add(
    'put',
    '/contacts/{id}/block',
    'block',
    '拉黑或解除拉黑',
    'contact_settings',
    ok,
    input: body({'blocked': boolean}),
  );
  add(
    'post',
    '/reports',
    'report',
    '提交用户举报',
    'reports media_assets',
    body({'id': id, 'status': choice('pending accepted dismissed')}),
    input: body(
      {'targetId': id, 'reason': str(40), 'description': str(500, 10)},
      {'evidenceId': id},
    ),
    retry: true,
  );
  final reply = body({'id': id}, {'text': str(60), 'voiceId': id});
  add(
    'get',
    '/me/replies',
    'listReplies',
    '快捷回复列表',
    'quick_replies',
    listOf(reply),
  );
  add(
    'post',
    '/me/replies',
    'createReply',
    '保存快捷文字或语音',
    'quick_replies media_assets',
    reply,
    input: {
      'oneOf': [
        body({'text': str(60)}),
        body({'voiceId': id}),
      ],
    },
  );
  add(
    'delete',
    '/me/replies/{id}',
    'deleteReply',
    '删除本人快捷回复',
    'quick_replies',
    ok,
  );

  final kind = choice('friend close cp');
  final invite = body({
    'id': id,
    'senderId': id,
    'peerId': id,
    'kind': kind,
    'state': choice('pending accepted rejected expired cancelled'),
    'expiresAt': date,
  });
  add(
    'get',
    '/relationships/requests',
    'listRequests',
    '查询本人收到及发出的申请',
    'relationship_requests',
    listOf(invite),
    query: cursor,
  );
  add(
    'post',
    '/relationships/requests',
    'invite',
    '发起好友、亲友或挚爱申请',
    'relationship_requests contact_settings',
    invite,
    input: body({'peerId': id, 'kind': kind}),
    retry: true,
  );
  add(
    'post',
    '/relationships/requests/{id}/decision',
    'decideInvite',
    '处理未到期申请',
    'relationship_requests relationships cp_members',
    invite,
    input: body({'action': choice('accept reject cancel')}),
  );
  add(
    'delete',
    '/relationships/{id}',
    'endRelation',
    '解除本人亲密关系',
    'relationships cp_members',
    ok,
  );
  add(
    'get',
    '/profiles/{id}/intimacy',
    'getIntimacy',
    '亲密互动面板及今日任务',
    'relationships intimacy_events messages',
    body(
      {
        'days': number,
        'today': number,
        'last30Days': number,
        'temperatureHundredths': number,
        'tasks': array(
          body({'source': choice('message call seat gift'), 'points': number}),
        ),
      },
      {'kind': kind, 'relationshipId': id},
    ),
  );
  add(
    'get',
    '/profiles/{id}/intimacy/history',
    'intimacyHistory',
    '陪伴轨迹',
    'intimacy_events',
    listOf(
      body({
        'source': choice('message call seat gift'),
        'points': number,
        'occurredAt': date,
      }),
    ),
    query: cursor,
  );
  final seat = body(
    {
      'seat': range(0, 8),
      'locked': boolean,
      'micOn': boolean,
      'revision': number,
    },
    {'userId': id},
  );
  final member = body({
    'userId': id,
    'role': choice('host moderator listener'),
    'muted': boolean,
    'validUntil': date,
  });
  final rtc = body({'channel': id, 'rtcToken': text, 'expiresAt': date});
  final roomState = body({
    'room': schema('Room'),
    'seats': array(seat),
    'eventSeq': number,
  });
  add(
    'post',
    '/rooms',
    'createRoom',
    '创建语音房及九个麦位',
    'rooms room_seats',
    roomState,
    input: body({'title': str(80), 'category': str(40), 'avatar': range(1, 7)}),
    retry: true,
  );
  add(
    'get',
    '/rooms/{id}',
    'getRoom',
    '房间与麦位快照',
    'rooms room_presence room_seats room_events',
    roomState,
  );
  add(
    'post',
    '/rooms/{id}/join',
    'joinRoom',
    '加入房间获取实时凭证',
    'rooms room_presence room_events',
    body({'sessionId': id, 'rtc': rtc, 'snapshot': roomState}),
  );
  add(
    'put',
    '/rooms/{id}/heartbeat',
    'heartbeat',
    '续期并按需刷新实时凭证',
    'room_presence',
    body({'validUntil': date}, {'rtc': rtc}),
    input: body({'sessionId': id}),
  );
  add(
    'delete',
    '/rooms/{id}/sessions/{sessionId}',
    'leaveRoom',
    '退出当前会话并释放麦位',
    'room_presence room_seats seat_requests room_events',
    ok,
  );
  add(
    'post',
    '/rooms/{id}/close',
    'closeRoom',
    '房主关闭房间',
    'rooms room_seats room_presence room_events seat_requests',
    ok,
  );
  add(
    'get',
    '/rooms/{id}/members',
    'getMembers',
    '查询有效在房成员',
    'room_presence',
    listOf(member),
    query: cursor,
  );
  add(
    'post',
    '/rooms/{id}/members/{userId}/action',
    'moderateMember',
    '房主或管理员操作成员',
    'room_presence rooms room_seats room_events',
    ok,
    input: body({'action': choice('mute unmute kick')}),
  );
  final seatReq = body({
    'id': id,
    'seat': range(1, 8),
    'userId': id,
    'status': choice('pending accepted rejected cancelled expired'),
  });
  add(
    'post',
    '/rooms/{id}/requests',
    'requestSeat',
    '申请普通麦位',
    'seat_requests room_presence room_seats',
    seatReq,
    input: body({'seat': range(1, 8)}),
  );
  add(
    'get',
    '/rooms/{id}/requests',
    'listSeatRequests',
    '房管查看上麦申请',
    'seat_requests room_presence',
    listOf(seatReq),
  );
  add(
    'post',
    '/rooms/{id}/requests/{requestId}/decision',
    'decideSeat',
    '审批上麦或本人取消',
    'seat_requests room_seats room_presence room_events',
    seatReq,
    input: body({'action': choice('accept reject cancel'), 'revision': number}),
    sql: 'claim_seat',
  );
  add(
    'put',
    '/rooms/{id}/seats/{seat}',
    'editSeat',
    '更新麦位与麦克风',
    'room_seats room_presence room_events',
    seat,
    input: body({
      'action': choice('claim leave lock unlock micOn micOff remove'),
      'revision': number,
    }),
    sql: 'claim_seat',
    note: 'claim 仅适用房主或获授权的自由麦位。revision 过期返回 409。',
  );
  add(
    'post',
    '/rooms/{id}/messages',
    'postRoomText',
    '发送公屏文字',
    'room_events room_presence',
    body({'seq': number}),
    input: body({'text': str(500)}),
  );
  add(
    'get',
    '/rooms/{id}/events',
    'pollEvents',
    '断线后补拉已提交事件',
    'room_events room_presence',
    listOf(
      body({
        'seq': number,
        'kind': choice('join leave seat message gift mute kick close'),
        'actorId': id,
        'payload': {'type': 'object', 'additionalProperties': true},
        'createdAt': date,
      }),
    ),
    query: {'afterSeq': number, 'limit': range(1, 100)},
  );
  final order = body({
    'id': id,
    'buyerId': id,
    'sellerId': id,
    'service': str(40),
    'rate': number,
    'maxMinutes': range(1, 180),
    'status': choice('pending accepted active completed cancelled refunded'),
    'charged': number,
    'createdAt': date,
  });
  add(
    'post',
    '/orders',
    'createOrder',
    '创建订单并预留金币',
    'service_orders wallets profiles',
    order,
    input: body({
      'sellerId': id,
      'service': str(40),
      'maxMinutes': range(1, 180),
    }),
    retry: true,
  );
  add(
    'get',
    '/orders',
    'orders',
    '查询本人订单',
    'service_orders',
    listOf(order),
    query: cursor,
  );
  add('get', '/orders/{id}', 'order', '查看订单', 'service_orders', order);
  add(
    'post',
    '/orders/{id}/decision',
    'orderDecision',
    '接单、拒单或取消',
    'service_orders wallets',
    order,
    input: body({'action': choice('accept reject cancel')}),
    retry: true,
  );
  final call = body(
    {
      'id': id,
      'orderId': id,
      'state': choice('ringing connected ended declined timeout'),
    },
    {'rtc': rtc, 'startedAt': date, 'endedAt': date},
  );
  add(
    'post',
    '/orders/{id}/calls',
    'startCall',
    '发起订单通话',
    'service_orders calls',
    call,
    retry: true,
  );
  add(
    'get',
    '/calls/{id}',
    'getCall',
    '查看通话并刷新实时凭证',
    'calls service_orders',
    call,
  );
  add(
    'post',
    '/calls/{id}/decision',
    'callDecision',
    '接听、拒绝或挂断',
    'calls service_orders wallets wallet_entries',
    call,
    input: body({'action': choice('accept decline hangup')}),
    retry: true,
  );
  add(
    'get',
    '/wallet',
    'wallet',
    '本人余额及冻结金额',
    'wallets',
    body({'balance': number, 'reserved': number, 'available': number}),
  );
  add(
    'get',
    '/wallet/entries',
    'ledger',
    '分页查询本人金币流水',
    'wallet_entries',
    listOf(
      body({
        'id': id,
        'kind': choice('recharge chargeback gift order refund'),
        'delta': {'type': 'integer'},
        'balanceAfter': number,
        'resourceId': id,
        'createdAt': date,
      }),
    ),
    query: cursor,
  );
  add(
    'get',
    '/wallet/packages',
    'coinPackages',
    '可售套餐及人民币分价',
    'coin_packages',
    listOf(body({'id': id, 'priceFen': number, 'coins': number})),
  );
  final recharge = body(
    {
      'id': id,
      'status': choice('pending paid closed refunded'),
      'priceFen': number,
      'coins': number,
    },
    {'paymentUrl': address},
  );
  add(
    'post',
    '/wallet/recharges',
    'recharge',
    '创建充值单',
    'coin_packages recharges wallets',
    recharge,
    input: body({'packageId': id, 'provider': id}),
    retry: true,
  );
  add(
    'get',
    '/wallet/recharges/{id}',
    'getRecharge',
    '查询本人充值结果',
    'recharges',
    recharge,
  );
  add(
    'post',
    '/payments/{provider}/events',
    'paymentEvent',
    '验签后的支付适配器事件',
    'payment_events recharges wallet_entries wallets',
    ok,
    payment: true,
    input: body({
      'eventId': str(128),
      'providerRef': str(128),
      'rechargeId': id,
      'kind': choice('paid refunded'),
      'priceFen': number,
      'currency': choice('CNY'),
    }),
    note: '仅限支付适配器，验签、商户和订单对账成功后入账。外部渠道原始回调以供应商文档为准。',
  );
  add(
    'get',
    '/gifts',
    'gifts',
    '查询礼物面板',
    'gifts',
    listOf(
      body({'id': id, 'title': str(40), 'imageUrl': address, 'coins': number}),
    ),
  );
  add(
    'post',
    '/gifts/send',
    'sendGift',
    '私聊或房间赠礼',
    'gifts gift_sends gift_recipients wallets wallet_entries room_seats room_events',
    body({
      'id': id,
      'totalCoins': number,
      'recipientIds': ids(9, 1),
      'balanceAfter': number,
    }),
    input: body(
      {'giftId': id, 'quantity': range(1, 999), 'recipientIds': ids(9, 1)},
      {'roomId': id},
    ),
    retry: true,
    note: '私聊限一人。全麦须传确认时的收礼人快照，席位变化返回 409。单价取服务端目录。',
  );
  add(
    'get',
    '/rooms/{id}/gifts',
    'giftWall',
    '房间礼物墙',
    'gift_sends gift_recipients gifts',
    listOf(
      body({
        'id': id,
        'senderId': id,
        'giftId': id,
        'recipientIds': ids(9, 1),
        'quantity': number,
        'createdAt': date,
      }),
    ),
    query: cursor,
  );
}
