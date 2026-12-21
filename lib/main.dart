import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'sync/outbox_queue.dart';
import 'sync/sync_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  await OutboxQueue.instance.hydrate();
  SyncManager.instance.startAutoSync();
  runApp(const GestorGastosApp());
}
