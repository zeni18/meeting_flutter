import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

final mediaDeviceProvider = Provider<MediaDevice>((_) => const MediaDevice());

/// A separate capture per press keeps cancellation independent of the next press.
abstract interface class ChatCapture {
  Future<bool> hasPermission({required bool request});
  Future<void> start();
  Stream<double> get level;
  Future<String?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

class MediaDevice {
  const MediaDevice();
  ChatCapture createCapture() => _Mic();
  Future<String?> pick(bool camera) async {
    final photo = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    if (photo == null) return null;
    return _localUrl(photo.path);
  }
}

String _localUrl(String path) => kIsWeb ? path : Uri.file(path).toString();

class _Mic implements ChatCapture {
  final _recorder = AudioRecorder();
  @override
  Future<bool> hasPermission({required bool request}) =>
      _recorder.hasPermission(request: request);
  @override
  Future<void> start() async {
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/voice-${DateTime.now().microsecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(
        encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
        sampleRate: kIsWeb ? 48000 : 44100,
        numChannels: 1,
        bitRate: 64000,
      ),
      path: path,
    );
  }

  @override
  Stream<double> get level => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((value) => ((value.current + 55) / 55).clamp(0.0, 1.0));
  @override
  Future<String?> stop() async {
    final path = await _recorder.stop();
    return path == null || path.isEmpty ? null : _localUrl(path);
  }

  @override
  Future<void> cancel() => _recorder.cancel();
  @override
  Future<void> dispose() => _recorder.dispose();
}
