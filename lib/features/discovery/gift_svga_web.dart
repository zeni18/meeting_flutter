import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

// svga_next needs dart:io and isolates. On web read only the embedded bitmap
// tracks written by tool/export_gifts.mjs, from the same bundled SVGA files.
class GiftSvga extends StatefulWidget {
  const GiftSvga(this.art, this.clock, {super.key});
  final int art;
  final Animation<double> clock;
  @override
  State<GiftSvga> createState() => _GiftSvgaState();
}

class _GiftSvgaState extends State<GiftSvga> {
  GiftTracks? tracks;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await GiftTracks.load(widget.art);
      if (!mounted) {
        result.dispose();
        return;
      }
      setState(() => tracks = result);
    } catch (e) {
      debugPrint('Gift ${widget.art} SVGA unavailable: $e');
    }
  }

  @override
  void dispose() {
    tracks?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: tracks == null ? null : _Particles(tracks!, widget.clock),
    ),
  );
}

typedef _Frame = ({double alpha, Rect layout, Float64List transform});
typedef _Track = ({ui.Image image, List<_Frame?> frames});

class GiftTracks {
  final _images = <String, ui.Image>{};
  final _layers = <_Track>[];
  late final Size size;
  int get frameCount => _layers.first.frames.length;
  int get layerCount => _layers.length;

  static Future<GiftTracks> load(int art) async {
    final bytes = await rootBundle.load('assets/gifts/$art.svga');
    final data = const ZLibDecoder().decodeBytes(
      Uint8List.sublistView(bytes),
      maxOutputSize: 512 * 1024,
    );
    final movie = _Reader(ByteData.sublistView(data));
    final tracks = GiftTracks();
    try {
      movie.field(1);
      final params = movie.field(2);
      tracks.size = Size(params.number(1), params.number(2));
      while (movie.has(3)) {
        final entry = movie.field(3);
        final key = entry.text(1);
        tracks._images[key] = await decodeImageFromList(entry.field(2).bytes);
      }
      while (movie.has(4)) {
        final layer = movie.field(4);
        final image = tracks._images[layer.text(1)]!;
        final frames = <_Frame?>[];
        while (layer.has(2)) {
          final frame = layer.field(2);
          final alpha = frame.number(1);
          if (alpha <= 0) {
            frames.add(null);
            continue;
          }
          final l = frame.field(2);
          final rect = Rect.fromLTWH(
            l.number(1),
            l.number(2),
            l.number(3),
            l.number(4),
          );
          final m = frame.field(3);
          frames.add((
            alpha: alpha,
            layout: rect,
            transform: Float64List.fromList([
              m.number(1),
              m.number(2),
              0,
              0,
              m.number(3),
              m.number(4),
              0,
              0,
              0,
              0,
              1,
              0,
              m.number(5),
              m.number(6),
              0,
              1,
            ]),
          ));
        }
        tracks._layers.add((image: image, frames: frames));
      }
      return tracks;
    } catch (_) {
      tracks.dispose();
      rethrow;
    }
  }

  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
  }
}

// The exporter writes ordered length-delimited and fixed32 protobuf fields.
class _Reader {
  _Reader(this.data);
  final ByteData data;
  int pos = 0;
  Uint8List get bytes => Uint8List.sublistView(data);
  bool has(int id) =>
      pos < data.lengthInBytes && data.getUint8(pos) == id * 8 + 2;

  _Reader field(int id) {
    if (!has(id)) throw FormatException('Missing SVGA field $id');
    pos++;
    int length = 0;
    for (int shift = 0; shift <= 21; shift += 7) {
      final byte = data.getUint8(pos++);
      length |= (byte & 127) << shift;
      if (byte < 128) {
        final start = pos;
        pos += length;
        return _Reader(ByteData.sublistView(data, start, pos));
      }
    }
    throw const FormatException('Invalid SVGA field length');
  }

  String text(int id) => utf8.decode(field(id).bytes);

  double number(int id) {
    if (data.getUint8(pos++) != id * 8 + 5) {
      throw FormatException('Missing float $id');
    }
    final value = data.getFloat32(pos, Endian.little);
    pos += 4;
    return value;
  }
}

class _Particles extends CustomPainter {
  _Particles(this.tracks, this.clock) : super(repaint: clock);
  final GiftTracks tracks;
  final Animation<double> clock;
  @override
  void paint(Canvas canvas, Size size) {
    final i = ((tracks.frameCount - 1) * clock.value).round();
    final paint = Paint()..filterQuality = FilterQuality.low;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(
      size.width / tracks.size.width,
      size.height / tracks.size.height,
    );
    for (final layer in tracks._layers) {
      final f = layer.frames[i];
      if (f == null) continue;
      final image = layer.image;
      paint.color = Colors.white.withValues(alpha: f.alpha);
      canvas.save();
      canvas.transform(f.transform);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        f.layout,
        paint,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Particles old) =>
      old.tracks != tracks || old.clock != clock;
}
