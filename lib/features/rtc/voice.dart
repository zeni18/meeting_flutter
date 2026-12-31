import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/preview_client.dart';
import '../../core/rtc/engine.dart';
import '../../core/rtc/factory.dart';
import '../../core/rtc/session.dart';
import '../../shared/providers.dart';
import '../chat/media_device.dart';
import '../operations/ledger.dart';

export '../../core/rtc/engine.dart' show RtcScene;
export '../../core/rtc/factory.dart' show rtcEnabled;
export '../../core/rtc/session.dart' show RtcSession, RtcStatus;

final voiceProvider = Provider((ref) {
  final owner = ref.watch(sessionProvider);
  final voice = Voice(
    ref.watch(ledgerProvider.notifier).rtcClient,
    ref.watch(mediaDeviceProvider),
  );
  void signedOut() {
    if (owner.user == null) unawaited(voice.current?.close());
  }

  owner.addListener(signedOut);
  ref.onDispose(() {
    owner.removeListener(signedOut);
    voice.dispose();
  });
  return voice;
});

/// Owns one native audio channel across full-screen, docked and call views.
class Voice with WidgetsBindingObserver {
  Voice(this.client, this.media, {this.factory = createRtcEngine}) {
    WidgetsBinding.instance.addObserver(this);
  }
  final PreviewClient? client;
  final MediaDevice media;
  final RtcFactory factory;
  RtcSession? current;
  bool get busy => current != null && !current!.ended;

  Future<bool> _permission() async {
    final capture = media.createCapture();
    try {
      return await capture.hasPermission(request: true);
    } finally {
      await capture.dispose();
    }
  }

  RtcSession open(RtcScene scene, String id, {String? invitation}) {
    final previous = current;
    final next = RtcSession(
      scene: scene,
      id: id,
      factory: factory,
      invitation: invitation,
      send: (path, data) async {
        if (client == null) throw const RtcFailure('请配置 CORE_API 和联调地址');
        return client!.command(path, data);
      },
      requestMicrophone: _permission,
    );
    current = next;
    unawaited(() async {
      await previous?.close();
      if (!next.ended && current == next) await next.start();
    }());
    return next;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      unawaited(current?.close());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      current?.background(state == AppLifecycleState.paused);
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(current?.close());
  }
}
