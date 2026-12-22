import 'package:material_ui/material_ui.dart';

import '../core/network/api.dart';

// One local 4×4 contact sheet. These images only appear in the offline demo.
List<int> albumFor(String id) => !useMock
    ? const []
    : switch (id) {
        'u2' => const [9, 10, 11, 12],
        'u3' => const [13, 14, 15],
        'u4' => const [16, 8],
        'u5' => const [10, 12],
        _ => const [],
      };

class DemoPhoto extends StatelessWidget {
  const DemoPhoto(this.tile, this.size, {super.key, this.radius = 5});
  final int tile;
  final double size, radius;
  @override
  Widget build(BuildContext context) {
    final i = tile - 1;
    final side = size * 1.025;
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: OverflowBox(
          minWidth: side * 4,
          maxWidth: side * 4,
          minHeight: side * 4,
          maxHeight: side * 4,
          alignment: Alignment(
            (i % 4 - 1.5) * side * 2 / (4 * side - size),
            (i ~/ 4 - 1.5) * side * 2 / (4 * side - size),
          ),
          child: Image.asset(
            'assets/ui/demo_photos.png',
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

Future<void> openAlbum(BuildContext context, List<int> photos, int index) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _Gallery(photos, index),
    );

class PhotoStrip extends StatelessWidget {
  const PhotoStrip(this.photos, {super.key, this.size = 47});
  final List<int> photos;
  final double size;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limits) {
      final side = ((limits.maxWidth - 4 * (photos.length - 1)) / photos.length)
          .clamp(1.0, size);
      return Row(
        children: [
          for (final (i, tile) in photos.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Semantics(
              button: true,
              label: '查看照片 ${i + 1}',
              child: GestureDetector(
                onTap: () => openAlbum(context, photos, i),
                child: DemoPhoto(tile, side),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery(this.photos, this.index);
  final List<int> photos;
  final int index;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late final controller = PageController(initialPage: widget.index);
  late int index = widget.index;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Stack(
      children: [
        PageView.builder(
          controller: controller,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => index = i),
          itemBuilder: (context, i) => Center(
            child: InteractiveViewer(
              maxScale: 3,
              child: DemoPhoto(
                widget.photos[i],
                MediaQuery.sizeOf(context).shortestSide
                    .clamp(1, 600)
                    .toDouble(),
                radius: 0,
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 12,
          child: IconButton(
            tooltip: '关闭',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ),
        Align(
          alignment: const Alignment(0, .88),
          child: Text('${index + 1} / ${widget.photos.length}'),
        ),
      ],
    ),
  );
}
