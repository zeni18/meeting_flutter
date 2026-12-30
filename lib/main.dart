import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

import 'core/network/api.dart';
import 'features/operations/ledger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  DemoStorage? storage;
  if (useMock) {
    try {
      storage = await DemoStorage.open();
    } catch (_) {
      storage = DemoStorage(null, null, previewOrigin());
      debugPrint('Local demo storage is unavailable.');
    }
  }
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [storageProvider.overrideWithValue(storage)],
      child: const VoiceApp(),
    ),
  );
}
