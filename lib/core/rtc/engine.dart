import '../../shared/models.dart';

enum RtcScene { live, call }

enum RtcRole { listener, speaker }

enum RtcEvent {
  reconnecting,
  recovered,
  peerJoined,
  peerLeft,
  renewGrant,
  failed,
}

/// Only an adapter interprets credentials. Never persist them in the ledger.
class RtcGrant {
  RtcGrant.fromJson(Json data)
    : provider = data['provider'] as String,
      channel = data['channel'] as String,
      userId = data['userId'] as String,
      scene = RtcScene.values.byName(data['scene']),
      role = RtcRole.values.byName(data['role']),
      expiresAt = DateTime.parse(data['expiresAt']),
      credentials = data['credentials'] as Json;

  final String provider, channel, userId;
  final RtcScene scene;
  final RtcRole role;
  final DateTime expiresAt;
  final Json credentials;
}

/// One session per engine. Joining must never implicitly open the microphone.
abstract interface class RtcEngine {
  Stream<RtcEvent> get events;
  Future<void> join(RtcGrant grant);
  Future<void> changeRole(RtcGrant grant);
  Future<void> setMicrophone(bool enabled);
  Future<void> setPlayback(bool enabled);
  Future<void> setSpeakerphone(bool enabled);
  Future<void> dispose();
}

/// Providers that enforce token expiry while connected can rotate it in place.
abstract interface class RenewableRtcEngine implements RtcEngine {
  Future<void> renewGrant(RtcGrant grant);
}

typedef RtcFactory = RtcEngine Function(String provider);

class RtcFailure implements Exception {
  const RtcFailure(this.message);
  final String message;
}
