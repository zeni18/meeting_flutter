import 'package:flutter/widgets.dart';
import 'package:svga_next/svga_next.dart';

class CallEffect extends StatelessWidget {
  const CallEffect({super.key});
  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? const SizedBox.shrink()
      : const RepaintBoundary(
          child: SvgaPlayer(
            source: SvgaSource.asset('assets/ui/calling_intimate_0.svga'),
            isLoop: true,
          ),
        );
}
