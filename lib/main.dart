import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'repositories/supabase_custody_repository.dart';
import 'repositories/supabase_finance_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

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
      systemNavigationBarColor: Color(0xFF2B2C2F),
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Color(0xFF2B2C2F),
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
  runApp(
    DompetBulananApp(
      repository: SupabaseFinanceRepository(client),
      custodyRepository: SupabaseCustodyRepository(client),
      auth: client.auth,
    ),
  );
}
