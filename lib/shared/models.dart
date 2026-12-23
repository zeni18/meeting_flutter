import 'package:freezed_annotation/freezed_annotation.dart';

part 'models.freezed.dart';
part 'models.g.dart';

typedef Json = Map<String, dynamic>;

@freezed
abstract class Profile with _$Profile {
  const factory Profile({
    required String id,
    required String name,
    required int avatar,
    required String bio,
    required List<String> tags,
    required bool online,
    required int coinsPerMinute,
    required String voiceUrl,
    required int age,
    required String gender,
    required String role,
    required String city,
    required String tone,
    required List<String> skills,
    required bool verified,
    required bool newcomer,
    required bool nearby,
  }) = _Profile;
  factory Profile.fromJson(Json json) => _$ProfileFromJson(json);
}

@freezed
abstract class Lounge with _$Lounge {
  const factory Lounge({
    required String id,
    required String title,
    required int avatar,
    required String category,
    required int popularity,
    required int participants,
    required bool playing,
    required bool favorite,
    required bool friends,
    required bool owned,
  }) = _Lounge;
  factory Lounge.fromJson(Json json) => _$LoungeFromJson(json);
}

@freezed
abstract class Message with _$Message {
  const factory Message({
    required String id,
    required String senderId,
    required String text,
    required DateTime sentAt,
    @Default('text') String type,
    @Default('') String mediaUrl,
    @Default(0) int durationSeconds,
  }) = _Message;
  factory Message.fromJson(Json json) => _$MessageFromJson(json);
}

@freezed
abstract class Conversation with _$Conversation {
  const factory Conversation({
    required Profile peer,
    required Message lastMessage,
  }) = _Conversation;
  factory Conversation.fromJson(Json json) => _$ConversationFromJson(json);
}

@freezed
abstract class Moment with _$Moment {
  const factory Moment({
    required String id,
    required Profile author,
    required String text,
    required DateTime createdAt,
  }) = _Moment;
  factory Moment.fromJson(Json json) => _$MomentFromJson(json);
}

@freezed
abstract class MatchResult with _$MatchResult {
  const factory MatchResult({
    required String id,
    required String status,
    required List<Profile> candidates,
  }) = _MatchResult;
  factory MatchResult.fromJson(Json json) => _$MatchResultFromJson(json);
}
