import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';

class SquarePage extends ConsumerWidget {
  const SquarePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('广场')),
    body: Result(
      ref.watch(momentsProvider),
      () => ref.invalidate(momentsProvider),
      (items) => RefreshIndicator(
        onRefresh: () => ref.refresh(momentsProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (items.isEmpty) const Center(child: Text('暂时没有动态')),
            for (final post in items)
              Card(
                color: panel,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: ListTile(
                    onTap: () => context.push('/user/${post.author.id}'),
                    leading: Avatar(post.author),
                    title: Text(
                      post.author.name,
                      style: const TextStyle(color: accent),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(post.text),
                    ),
                    trailing: Text(
                      TimeOfDay.fromDateTime(post.createdAt.toLocal())
                          .format(context),
                      style: const TextStyle(color: muted),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
