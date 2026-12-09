import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'offline/offline_store.dart';
import 'offline/offline_sync.dart';
import 'repositories/offline_first_custody_repository.dart';
import 'repositories/offline_first_finance_repository.dart';
import 'repositories/offline_first_gold_repository.dart';
import 'repositories/supabase_custody_repository.dart';
import 'repositories/supabase_finance_repository.dart';
import 'repositories/supabase_gold_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final configuredSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  final configuredSupabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  final supabaseUrl = configuredSupabaseUrl.isEmpty
      ? 'https://tkhjcqksqgjzjnzpapqi.supabase.co'
      : configuredSupabaseUrl;
  final supabasePublishableKey = configuredSupabasePublishableKey.isEmpty
      ? 'sb_publishable_nCEVYgE_ojxpVtxkwm6wMQ_q09_Fmdt'
      : configuredSupabasePublishableKey;
  const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '814513452881-s5sikl527ftuhaggr34bm0f32ccstvp4.apps.googleusercontent.com',
  );

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  if (!kIsWeb && googleWebClientId.isNotEmpty) {
    await GoogleSignIn.instance.initialize(serverClientId: googleWebClientId);
  }
  final client = Supabase.instance.client;
  final offlineStore = OfflineStore.forCurrentPlatform();
  final financeRepository = OfflineFirstFinanceRepository(
    remote: SupabaseFinanceRepository(client),
    store: offlineStore,
    currentUserId: () => client.auth.currentUser?.id,
  );
  final custodyRepository = OfflineFirstCustodyRepository(
    remote: SupabaseCustodyRepository(client),
    store: offlineStore,
    currentUserId: () => client.auth.currentUser?.id,
  );
  final goldRepository = OfflineFirstGoldRepository(
    remote: SupabaseGoldRepository(client),
    store: offlineStore,
    currentUserId: () => client.auth.currentUser?.id,
  );
  final offlineSyncService = OfflineSyncService([
    financeRepository,
    custodyRepository,
    goldRepository,
  ]);
  offlineSyncService.start();
  runApp(
    DompetBulananApp(
      repository: financeRepository,
      custodyRepository: custodyRepository,
      goldRepository: goldRepository,
      auth: client.auth,
    ),
  );
}
