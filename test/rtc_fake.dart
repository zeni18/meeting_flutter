import 'dart:async';

import 'package:metting_flutter/core/rtc/engine.dart';

/// Test adapter. No native audio devices or cloud traffic.
class MockRtcEngine implements RtcEngine {
  final signals = StreamController<RtcEvent>.broadcast(sync: true);
  @override
  Stream<RtcEvent> get events => signals.stream;
  RtcGrant? grant;
  bool capturing = false, listening = true, speakerphone = false;
  int disposed = 0;
  @override
  Future<void> join(RtcGrant grant) async {
    this.grant = grant;
  }

  @override
  Future<void> changeRole(RtcGrant grant) async {
    this.grant = grant;
  }

  @override
  Future<void> setMicrophone(bool enabled) async {
    capturing = enabled;
  }

  @override
  Future<void> setPlayback(bool enabled) async {
    listening = enabled;
  }

  @override
  Future<void> setSpeakerphone(bool enabled) async {
    speakerphone = enabled;
  }

  @override
  Future<void> dispose() async {
    capturing = false;
    disposed++;
    await signals.close();
  }
}
