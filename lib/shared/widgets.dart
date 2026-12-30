import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../core/network/api.dart';
import 'models.dart';
import 'demo_media.dart';

void notice(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));
}

class RetryView extends StatelessWidget {
  const RetryView(this.text, this.retry, {super.key, this.label = '重新加载'});
  final String text, label;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text),
        TextButton(onPressed: retry, child: Text(label)),
      ],
    ),
  );
}

class Result<T> extends StatelessWidget {
  const Result(this.state, this.retry, this.builder, {super.key});
  final AsyncValue<T> state;
  final VoidCallback retry;
  final Widget Function(T) builder;
  @override
  Widget build(BuildContext context) => state.when(
    data: builder,
    error: (e, _) => RetryView(errorText(e), retry),
    loading: () => const Center(child: CircularProgressIndicator()),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.title, this.action, {super.key});
  final String title;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: action == null ? 0.55 : 1,
    child: Container(
      decoration: BoxDecoration(
        gradient: brand,
        borderRadius: BorderRadius.circular(32),
      ),
      child: TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
        ).copyWith(overlayColor: phoneOverlay),
        child: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.p, {super.key, this.size = 54, this.showOnline = true});
  final bool showOnline;
  final Profile p;
  final double size;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Portrait(p.avatar, size),
      if (showOnline && p.online)
        Positioned(
          right: 1,
          bottom: 1,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: const Color(0xff50e4b6),
              border: Border.all(color: panel, width: 2),
              shape: BoxShape.circle,
            ),
          ),
        ),
    ],
  );
}

class Portrait extends StatelessWidget {
  const Portrait(this.id, this.size, {super.key});
  final int id;
  final double size;
  @override
  Widget build(BuildContext context) => useMock && id >= 1 && id <= 16
      ? DemoPhoto(id, size, radius: size / 2)
      : CustomPaint(size: Size.square(size), painter: _Portrait(id));
}

class CrownedPortrait extends StatelessWidget {
  const CrownedPortrait(this.id, {super.key, required this.diameter});
  final int id;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    // The 240×300 asset has a 60px crown above a 240px circular frame.
    // End the photo halfway under the 8px gold stroke to avoid a visible seam.
    final scale = diameter / 240;
    return SizedBox(
      width: diameter,
      height: 300 * scale,
      child: Stack(
        children: [
          Positioned(
            left: 4 * scale,
            top: 64 * scale,
            child: Portrait(id, 232 * scale),
          ),
          Positioned.fill(
            child: Image.asset(
              'assets/ui/biz_ic_rank_avatar_1.webp',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _Portrait extends CustomPainter {
  _Portrait(this.seed);
  final int seed;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    c.clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)));
    final hue = (seed * 57 + 248) % 360;
    Color tone(double l) =>
        HSLColor.fromAHSL(1, hue.toDouble(), .62, l).toColor();
    final brush = Paint();
    void oval(double x, double y, double w, double h, Color co) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      brush..color = co,
    );
    final hair = tone(.23),
        skin = seed.isEven ? const Color(0xffffdfc9) : const Color(0xffffcdaf);
    oval(50, 50, 102, 102, tone(.8));
    oval(50, 57, 72, 88, hair);
    if (seed.isOdd) oval(74, 18, 32, 32, hair);
    oval(50, 107, 76, 57, tone(.51));
    oval(50, 52, 60, 61, skin);
    oval(seed.isEven ? 32 : 65, 29, 41, 25, hair);
    oval(seed.isEven ? 65 : 32, 25, 29, 22, hair);
    for (final x in [38.0, 62.0]) {
      oval(x, 55, 5, 8, hair);
      oval(x + (x - 50) * .35, 63, 11, 5, const Color(0xffff9a9e));
    }
    c.drawArc(
      const Rect.fromLTWH(43, 59, 14, 10),
      .25,
      2.64,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = hair,
    );
    c.drawArc(
      const Rect.fromLTWH(12, 12, 76, 82),
      3.0,
      3.46,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white,
    );
    for (final x in [14.0, 86.0]) {
      oval(x, 55, 15, 30, Colors.white);
      oval(x, 55, 8, 19, tone(.6));
    }
  }

  @override
  bool shouldRepaint(_Portrait old) => old.seed != seed;
}

final playingProvider = NotifierProvider.autoDispose<VoicePlayback, String?>(
  VoicePlayback.new,
);

class VoicePlayback extends Notifier<String?> {
  AudioPlayer? _player;
  @override
  String? build() {
    ref.onDispose(() {
      _player?.dispose();
    });
    return null;
  }

  Future<void> stop() async {
    state = null;
    await _player?.stop();
  }

  Future<void> toggle(String url) async {
    if (state == url) return stop();
    final player = _player ??= AudioPlayer();
    state = url;
    try {
      await player.setAudioSource(
        url.startsWith('asset:') && useMock
            ? AudioSource.asset(url.substring(6))
            : AudioSource.uri(Uri.parse(url)),
      );
      if (ref.mounted && state == url) await player.play();
    } finally {
      if (ref.mounted && state == url) state = null;
    }
  }
}

class VoiceButton extends ConsumerWidget {
  const VoiceButton(
    this.profile, {
    super.key,
    this.compact = false,
    this.profileScale,
    this.chatScale,
  });
  final double? profileScale;
  final double? chatScale;
  final bool compact;
  final Profile profile;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = profile.voiceUrl;
    final playing = ref.watch(playingProvider) == url;
    Future<void> toggle() async {
      try {
        await ref.read(playingProvider.notifier).toggle(url);
      } catch (_) {
        if (context.mounted) notice(context, '语音暂时无法播放');
      }
    }

    const durations = {1: 4, 2: 3, 3: 4, 4: 3, 5: 3, 6: 4};
    final length = useMock ? durations[profile.avatar] : null;
    if (chatScale case final s?) {
      return Semantics(
        button: true,
        label: playing ? '暂停试听' : '试听${profile.name}',
        child: GestureDetector(
          onTap: toggle,
          child: Container(
            width: 65 * s,
            height: 20 * s,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff4c2979), Color(0xff822772)],
              ),
              borderRadius: BorderRadius.circular(20 * s),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (playing)
                  Icon(Icons.pause_circle_filled, size: 16 * s, color: accent)
                else
                  Image.asset(
                    'assets/ui/ic_tweet_voice_play_female.webp',
                    width: 16 * s,
                  ),
                Image.asset(
                  'assets/ui/biz_ic_sound_wave_13.webp',
                  width: 24 * s,
                ),
                if (length != null)
                  Text(
                    '$length″',
                    style: TextStyle(
                      color: const Color(0xffff95e6),
                      fontSize: 10 * s,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final u = profileScale;
    if (u != null) {
      return Semantics(
        label: playing ? '暂停试听' : '试听${profile.name}',
        button: true,
        child: GestureDetector(
          onTap: toggle,
          child: Container(
            width: 90 * u,
            height: 67 * u,
            padding: EdgeInsets.fromLTRB(3 * u, 0, 5 * u, 0),
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/ui/bxuser_ic_voice_bg.webp'),
                fit: BoxFit.fill,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (playing)
                    Icon(Icons.pause_circle_filled, size: 20 * u, color: accent)
                  else
                    Image.asset(
                      'assets/ui/ic_audio_bubble_2_play.webp',
                      width: 20 * u,
                    ),
                  SizedBox(width: 3 * u),
                  Text(profile.tone, style: TextStyle(fontSize: 12 * u)),
                  if (length != null)
                    Text(
                      '  $length″',
                      style: TextStyle(
                        fontSize: 11 * u,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: playing ? '暂停试听' : '试听${profile.name}',
      child: TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: compact ? const Size(0, 20) : null,
          tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
          iconSize: compact ? 14 : null,
          backgroundColor: compact
              ? const Color(0xff843075)
              : const Color(0xff493372),
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 12),
        ),
        onPressed: toggle,
        icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        label: compact
            ? Text(
                profile.tone,
                style: const TextStyle(fontSize: 10, color: Color(0xffffa4df)),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final h in [6, 13, 20, 9, 15, 6, 10])
                    Container(
                      width: 3,
                      height: h.toDouble(),
                      margin: const EdgeInsets.only(right: 2),
                      decoration: BoxDecoration(
                        color: playing ? Colors.white : accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class PersonCard extends StatelessWidget {
  const PersonCard(this.person, {super.key});
  final Profile person;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    color: panel,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/user/${person.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Avatar(person, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    person.tags.join('  ·  '),
                    style: const TextStyle(fontSize: 12, color: accent),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      person.bio,
                      style: const TextStyle(color: muted),
                    ),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      if (person.voiceUrl.isNotEmpty) VoiceButton(person),
                      Text(
                        '${person.coinsPerMinute} 金币/分钟',
                        style: const TextStyle(
                          color: Color(0xffffd58f),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
