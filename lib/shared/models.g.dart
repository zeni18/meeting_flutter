// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Profile _$ProfileFromJson(Map<String, dynamic> json) => _Profile(
  id: json['id'] as String,
  name: json['name'] as String,
  avatar: (json['avatar'] as num).toInt(),
  bio: json['bio'] as String,
  tags: (json['tags'] as List<dynamic>).map((e) => e as String).toList(),
  online: json['online'] as bool,
  coinsPerMinute: (json['coinsPerMinute'] as num).toInt(),
  voiceUrl: json['voiceUrl'] as String,
  age: (json['age'] as num).toInt(),
  gender: json['gender'] as String,
  role: json['role'] as String,
  city: json['city'] as String,
  tone: json['tone'] as String,
  skills: (json['skills'] as List<dynamic>).map((e) => e as String).toList(),
  verified: json['verified'] as bool,
  newcomer: json['newcomer'] as bool,
  nearby: json['nearby'] as bool,
);

Map<String, dynamic> _$ProfileToJson(_Profile instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'avatar': instance.avatar,
  'bio': instance.bio,
  'tags': instance.tags,
  'online': instance.online,
  'coinsPerMinute': instance.coinsPerMinute,
  'voiceUrl': instance.voiceUrl,
  'age': instance.age,
  'gender': instance.gender,
  'role': instance.role,
  'city': instance.city,
  'tone': instance.tone,
  'skills': instance.skills,
  'verified': instance.verified,
  'newcomer': instance.newcomer,
  'nearby': instance.nearby,
};

_Lounge _$LoungeFromJson(Map<String, dynamic> json) => _Lounge(
  id: json['id'] as String,
  title: json['title'] as String,
  avatar: (json['avatar'] as num).toInt(),
  category: json['category'] as String,
  popularity: (json['popularity'] as num).toInt(),
  participants: (json['participants'] as num).toInt(),
  playing: json['playing'] as bool,
  favorite: json['favorite'] as bool,
  friends: json['friends'] as bool,
  owned: json['owned'] as bool,
);

Map<String, dynamic> _$LoungeToJson(_Lounge instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'avatar': instance.avatar,
  'category': instance.category,
  'popularity': instance.popularity,
  'participants': instance.participants,
  'playing': instance.playing,
  'favorite': instance.favorite,
  'friends': instance.friends,
  'owned': instance.owned,
};

_Message _$MessageFromJson(Map<String, dynamic> json) => _Message(
  id: json['id'] as String,
  senderId: json['senderId'] as String,
  text: json['text'] as String,
  sentAt: DateTime.parse(json['sentAt'] as String),
  type: json['type'] as String? ?? 'text',
  mediaUrl: json['mediaUrl'] as String? ?? '',
  durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$MessageToJson(_Message instance) => <String, dynamic>{
  'id': instance.id,
  'senderId': instance.senderId,
  'text': instance.text,
  'sentAt': instance.sentAt.toIso8601String(),
  'type': instance.type,
  'mediaUrl': instance.mediaUrl,
  'durationSeconds': instance.durationSeconds,
};

_Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    _Conversation(
      peer: Profile.fromJson(json['peer'] as Map<String, dynamic>),
      lastMessage: Message.fromJson(
        json['lastMessage'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'peer': instance.peer,
      'lastMessage': instance.lastMessage,
    };

_Moment _$MomentFromJson(Map<String, dynamic> json) => _Moment(
  id: json['id'] as String,
  author: Profile.fromJson(json['author'] as Map<String, dynamic>),
  text: json['text'] as String,
  createdAt: DateTime.parse(json['createdAt'] as String),
);

Map<String, dynamic> _$MomentToJson(_Moment instance) => <String, dynamic>{
  'id': instance.id,
  'author': instance.author,
  'text': instance.text,
  'createdAt': instance.createdAt.toIso8601String(),
};

_MatchResult _$MatchResultFromJson(Map<String, dynamic> json) => _MatchResult(
  id: json['id'] as String,
  status: json['status'] as String,
  candidates: (json['candidates'] as List<dynamic>)
      .map((e) => Profile.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$MatchResultToJson(_MatchResult instance) =>
    <String, dynamic>{
      'id': instance.id,
      'status': instance.status,
      'candidates': instance.candidates,
    };
