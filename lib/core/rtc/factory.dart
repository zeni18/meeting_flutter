import 'engine.dart';
import 'unsupported.dart' if (dart.library.io) 'native.dart' as platform;

const rtcEnabled = bool.fromEnvironment('RTC_ENABLED');

RtcEngine createRtcEngine(String provider) => platform.create(provider);
