import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api.dart';
import '../core/storage/local_store.dart';
import 'models.dart';
import 'repository.dart';

final localProvider = Provider<LocalStore>((ref) {
  final store = DeviceStore(useMock ? 'mock' : Uri.parse(apiBase).host);
  ref.onDispose(store.close);
  return store;
});
final repositoryProvider = Provider((ref) {
  final client = ApiClient();
  ref.onDispose(() => client.dio.close(force: true));
  return VoiceRepository(client);
});

class Session extends ChangeNotifier {
  Session(this.repo, this.store) {
    repo.api.onExpired = expire;
  }
  final VoiceRepository repo;
  final LocalStore store;
  bool loading = true;
  Profile? user;
  Object? failure;
  Future<void> restore() async {
    loading = true;
    failure = null;
    notifyListeners();
    try {
      repo.api.token = await store.readToken();
      if (repo.api.token != null) user = await repo.me();
    } catch (e) {
      if (repo.api.token != null) failure = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> login(String phone, String code) async {
    final token = await repo.login(phone, code);
    repo.api.token = token;
    try {
      final profile = await repo.me();
      await store.saveToken(token);
      user = profile;
      notifyListeners();
    } catch (_) {
      repo.api.token = null;
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await repo.logout();
    } finally {
      await expire();
    }
  }

  Future<void> expire() async {
    repo.api.token = null;
    user = null;
    failure = null;
    notifyListeners();
    await store.saveToken(null);
  }

  @override
  void dispose() {
    repo.api.onExpired = null;
    super.dispose();
  }
}

final sessionProvider = Provider((ref) {
  final session = Session(
    ref.watch(repositoryProvider),
    ref.watch(localProvider),
  );
  ref.onDispose(session.dispose);
  unawaited(session.restore());
  return session;
});
final profilesProvider = FutureProvider.autoDispose
    .family<List<Profile>, String>(
      (ref, q) => ref.watch(repositoryProvider).profiles(q),
    );
final profileProvider = FutureProvider.autoDispose.family<Profile, String>(
  (ref, id) => ref.watch(repositoryProvider).profile(id),
);
final roomsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(repositoryProvider).rooms(),
);
final momentsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(repositoryProvider).moments(),
);
final conversationsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(repositoryProvider).conversations(),
);
final messagesProvider = FutureProvider.autoDispose
    .family<List<Message>, String>(
      (ref, id) => ref.watch(repositoryProvider).messages(id),
    );
