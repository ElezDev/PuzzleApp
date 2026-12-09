import 'package:supabase_flutter/supabase_flutter.dart';

/// Cloud is optional. Fill env.json (gitignored) and run:
/// flutter run --dart-define-from-file=env.json
/// Without both values the app stays on the local database.
class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  static bool _ready = false;
  static bool get isReady => _ready;

  static Future<void> initialize() async {
    if (!isConfigured || _ready) return;
    await Supabase.initialize(url: url, publishableKey: anonKey);
    _ready = true;
  }
}
