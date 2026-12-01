import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The one Supabase client the app uses. Repositories get it from here
/// (never from `Supabase.instance` directly) so tests can swap it.
final supabaseClientProvider = Provider<SupabaseClient>((ref) => Supabase.instance.client);
