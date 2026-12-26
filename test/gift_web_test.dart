import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:metting_flutter/features/discovery/gift_svga_web.dart';

void main() {
  testWidgets('Web 播放器可读取全部礼物的位图和变换轨迹', (t) async {
    await t.runAsync(() async {
      for (int art = 0; art < 16; art++) {
        final tracks = await GiftTracks.load(art);
        try {
          expect(tracks.size, const Size(375, 720));
          expect(tracks.frameCount, 72);
          expect(tracks.layerCount, greaterThanOrEqualTo(32));
        } finally {
          tracks.dispose();
        }
      }
    });
  });
}
