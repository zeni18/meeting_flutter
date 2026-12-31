import 'dart:io';

import 'agora_engine.dart';
import 'engine.dart';
import 'trtc_engine.dart';
import 'unsupported.dart' as unsupported;

RtcEngine create(String provider) {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return unsupported.create(provider);
  }
  return switch (provider) {
    'agora' => AgoraEngine(),
    'trtc' => TrtcEngine(),
    _ => throw const RtcFailure('当前客户端不支持该语音服务'),
  };
}
