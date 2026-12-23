import 'package:metting_flutter/features/chat/media_device.dart';

class TestMediaDevice implements MediaDevice {
  bool granted = true;
  int started = 0, cancelled = 0, saved = 0;
  bool? camera;
  @override
  Future<String?> pick(bool camera) async {
    this.camera = camera;
    return 'asset:assets/ui/room_ocean.png';
  }

  @override
  ChatCapture createCapture() => _TestMic(this);
}

class _TestMic implements ChatCapture {
  _TestMic(this.device);
  final TestMediaDevice device;
  @override
  Future<bool> hasPermission({required bool request}) async => device.granted;
  @override
  Future<void> start() async {
    device.started++;
  }

  @override
  Stream<double> get level => Stream.value(.86);
  @override
  Future<String?> stop() async {
    device.saved++;
    return 'asset:assets/audio/6.wav';
  }

  @override
  Future<void> cancel() async {
    device.cancelled++;
  }

  @override
  Future<void> dispose() async {}
}
