import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/network/api.dart';
import '../../shared/models.dart';
import '../../shared/providers.dart';
import '../../shared/widgets.dart';

class MatchPage extends ConsumerStatefulWidget {
  const MatchPage({super.key});
  @override
  ConsumerState<MatchPage> createState() => _MatchState();
}

class _MatchState extends ConsumerState<MatchPage> {
  String type = '聊天';
  final request = TextEditingController();
  MatchResult? result;
  bool busy = false;
  Timer? timer;
  Object? error;
  @override
  void initState() {
    super.initState();
    ref.read(localProvider).lastType().then((v) {
      if (mounted && result == null && !busy && v == '听歌') {
        setState(() => type = v!);
      }
    });
  }

  @override
  void dispose() {
    request.dispose();
    timer?.cancel();
    super.dispose();
  }

  Future<void> publish() async {
    setState(() => busy = true);
    try {
      final repo = ref.read(repositoryProvider);
      await ref.read(localProvider).saveType(type);
      final data = await repo.publish(type, request.text.trim());
      if (!mounted) return;
      result = data;
      poll();
    } catch (e) {
      if (mounted) notice(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void poll() {
    timer?.cancel();
    final id = result?.id;
    if (result?.status != 'waiting' || id == null) return;
    timer = Timer(const Duration(seconds: 1), () async {
      try {
        final data = await ref.read(repositoryProvider).match(id);
        if (!mounted || result?.id != id || busy) return;
        setState(() => result = data);
        poll();
      } catch (e) {
        if (mounted && !busy && result?.id == id) setState(() => error = e);
      }
    });
  }

  Future<void> reset() async {
    timer?.cancel();
    setState(() => busy = true);
    try {
      if (result!.status == 'waiting') {
        await ref.read(repositoryProvider).cancel(result!.id);
      }
      result = null;
      error = null;
    } catch (e) {
      if (mounted) {
        notice(context, errorText(e));
        poll();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = result;
    return Scaffold(
      appBar: AppBar(title: const Text('滴个陪伴')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (data == null) ...[
            const SizedBox(height: 24),
            const Icon(
              Icons.spatial_audio_off_rounded,
              size: 74,
              color: accent,
            ),
            const SizedBox(height: 24),
            Text('今天想做什么？', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              children: [
                for (final t in ['聊天', '听歌'])
                  ChoiceChip(
                    label: Text(t),
                    selected: type == t,
                    onSelected: busy ? null : (_) => setState(() => type = t),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: request,
              enabled: !busy,
              maxLines: 4,
              maxLength: 100,
              decoration: const InputDecoration(
                hintText: '写下具体要求，比如想听温柔的声音（选填）',
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton('立即滴个陪伴', busy ? null : publish),
          ] else ...[
            if (error != null)
              RetryView(errorText(error), () {
                setState(() => error = null);
                poll();
              })
            else if (data.status == 'waiting') ...[
              const SizedBox(height: 85),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 25),
              const Center(child: Text('正在为你召集优质声音…')),
              const SizedBox(height: 40),
            ] else ...[
              Text(
                data.candidates.isEmpty
                    ? '暂时没有匹配的声音'
                    : '为你找到 ${data.candidates.length} 位陪伴者',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              for (final p in data.candidates) PersonCard(p),
            ],
            OutlinedButton(
              onPressed: busy ? null : reset,
              child: Text(data.status == 'waiting' ? '取消匹配' : '重新匹配'),
            ),
          ],
        ],
      ),
    );
  }
}
