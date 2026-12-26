import 'package:material_ui/material_ui.dart';
import 'package:svga_next/svga_next.dart';

// The room clock also drives the flight and combo. A late decode seeks to the
// current frame rather than starting a second, unsynchronised timeline.
class GiftSvga extends StatefulWidget {
  const GiftSvga(this.art, this.clock, {super.key});
  final int art;
  final Animation<double> clock;

  @override
  State<GiftSvga> createState() => _GiftSvgaState();
}

class _GiftSvgaState extends State<GiftSvga>
    with SingleTickerProviderStateMixin {
  late final player = SvgaController(vsync: this);

  @override
  void initState() {
    super.initState();
    widget.clock.addListener(sync);
    load();
  }

  Future<void> load() async {
    try {
      final movie = await SvgaLoader.load(
        SvgaSource.asset('assets/gifts/${widget.art}.svga'),
      );
      try {
        if (!mounted) return;
        player.movie = movie;
        sync();
      } finally {
        movie.release();
      }
    } catch (error) {
      // The Flutter artwork, glints and flight remain usable if a file fails.
      debugPrint('Gift ${widget.art} SVGA unavailable: $error');
    }
  }

  void sync() {
    final movie = player.movie;
    if (movie == null) return;
    final frame = ((movie.frameCount - 1) * widget.clock.value).round();
    if (frame != player.frame) player.seekTo(frame);
  }

  @override
  void dispose() {
    widget.clock.removeListener(sync);
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: SvgaPainter(controller: player, fit: BoxFit.fill),
    ),
  );
}
