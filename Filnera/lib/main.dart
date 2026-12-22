import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/services/profile_store.dart';
import 'core/services/session_service.dart';
import 'core/services/theme_service.dart';
import 'features/shop/shop_store.dart';
import 'features/notifications/data/notification_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  final supabaseUrl = dotenv.env['SUPABASE_URL'];
  final supabasePublishableKey = dotenv.env['SUPABASE_ANON_KEY'];
  if (supabaseUrl == null ||
      supabaseUrl.isEmpty ||
      supabasePublishableKey == null ||
      supabasePublishableKey.isEmpty) {
    throw StateError('SUPABASE_URL and SUPABASE_ANON_KEY must be configured.');
  }
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  await ProfileStore.initialize();
  await SessionService.bootstrap();
  await ShopStore.initialize();
  await NotificationStore.initialize();
  await ThemePreferenceService.bootstrap();
  runApp(const FilneraApp());
}
