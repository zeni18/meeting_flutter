import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/account/account.dart';
import '../features/chat/chat.dart';
import '../features/discovery/discovery.dart';
import '../features/discovery/profile_page.dart';
import '../features/discovery/rooms.dart';
import '../features/discovery/live_room.dart';
import '../features/discovery/gift_stage.dart';
import '../features/community/community.dart';
import '../features/match/match.dart';
import '../shared/providers.dart';
import '../shared/widgets.dart';
import '../shared/social.dart';
import 'theme.dart';

const tabs = [
  ('/home', '陪伴', 'meet', GiftStage(child: HomePage())),
  ('/square', '广场', 'square', SquarePage()),
  ('/rooms', '房间', 'home', RoomPage()),
  ('/message', '消息', 'msg', InboxPage()),
  ('/mine', '我的', 'me', MinePage()),
];

final routerProvider = Provider((ref) {
  final auth = ref.watch(sessionProvider);
  final router = GoRouter(
    initialLocation: '/home',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      if (auth.loading || auth.failure != null || auth.user == null) {
        final dest = auth.loading || auth.failure != null
            ? '/splash'
            : '/login';
        if (path == dest) return null;
        final next = path == '/login' || path == '/splash'
            ? state.uri.queryParameters['next']
            : state.uri.toString();
        return Uri(
          path: dest,
          queryParameters: next == null ? null : {'next': next},
        ).toString();
      }
      if (path == '/login' || path == '/splash' || path == '/') {
        final next = state.uri.queryParameters['next'];
        if (next != null &&
            RegExp(
              r'^/(home|meet|square|rooms|search|message|mine|user|chat)(/|$)',
            ).hasMatch(next)) {
          return next;
        }
        return '/home';
      }
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      body: RetryView('没有找到此页面', () => context.go('/home'), label: '返回首页'),
    ),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => Scaffold(
          body: auth.failure == null
              ? const Center(child: CircularProgressIndicator())
              : RetryView('暂时无法恢复登录', auth.restore),
        ),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/meet', builder: (_, _) => const MatchPage()),
      GoRoute(
        path: '/search',
        builder: (_, _) => const GiftStage(child: SearchPage()),
      ),
      GoRoute(path: '/mine/posts', builder: (_, _) => const MyPostsPage()),
      GoRoute(path: '/mine/rooms', builder: (_, _) => const MyRoomsPage()),
      GoRoute(
        path: '/rooms/:id',
        builder: (_, state) => GiftStage(
          key: ValueKey(state.pathParameters['id']!),
          child: LiveRoomPage(state.pathParameters['id']!),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, _, shell) => Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  shell,
                  const Positioned(right: 10, bottom: 20, child: RoomDock()),
                ],
              ),
            ),
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(color: Color(0xff1a0726)),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () => shell.goBranch(
                          i,
                          initialLocation: shell.currentIndex == i,
                        ),
                        child: SizedBox(
                          height:
                              MediaQuery.sizeOf(context).width.clamp(360, 450) /
                              7.5,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              NavArt(
                                'assets/ui/ic_nav_${tabs[i].$3}${shell.currentIndex == i ? "_select" : ""}.webp',
                                tabs[i].$1,
                              ),
                              Text(
                                tabs[i].$2,
                                style: TextStyle(
                                  height: 1.25,
                                  fontSize: 10,
                                  color: shell.currentIndex == i
                                      ? const Color(0xffff58ca)
                                      : const Color(0xff635476),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        branches: [
          for (final tab in tabs)
            StatefulShellBranch(
              routes: [GoRoute(path: tab.$1, builder: (_, _) => tab.$4)],
            ),
        ],
      ),
      GoRoute(
        path: '/user/:id',
        builder: (_, s) => GiftStage(
          key: ValueKey(s.pathParameters['id']!),
          child: ProfilePage(s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, s) => GiftStage(
          key: ValueKey(s.pathParameters['id']!),
          child: ChatPage(s.pathParameters['id']!),
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class VoiceApp extends ConsumerWidget {
  const VoiceApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: '花选',
    debugShowCheckedModeBanner: false,
    theme: voiceTheme,
    builder: (context, child) => GiftStage(headlines: true, child: child!),
    routerConfig: ref.watch(routerProvider),
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
  );
}
