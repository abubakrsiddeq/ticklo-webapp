import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/events/domain/university.dart';

/// AUTH-04 profile: the same columns and rules as web/app/me/profile/actions.ts.
/// RLS lets a person update only their own name, phone, university and photo.
class ProfileRepository {
  ProfileRepository(this._db);
  final SupabaseClient _db;

  Future<Profile?> fetch(String userId) async {
    final row = await _db
        .from('profiles')
        .select(
          'id, email, full_name, phone, university_id, avatar_url, deletion_requested_at, is_admin, '
          'universities!profiles_university_id_fkey ( id, name, short_name, city )',
        )
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  /// Approved universities for the picker, A to Z.
  Future<List<University>> universities() async {
    final rows = await _db
        .from('universities')
        .select('id, name, short_name, city')
        .eq('status', 'approved')
        .order('name');
    return rows.map(University.fromJson).toList();
  }

  /// D-057 "Other": files (or reuses) a pending university that TickLO checks.
  Future<String> requestUniversity({required String name, required String city}) async {
    final id = await _db.rpc<String>('request_university', params: {'p_name': name, 'p_city': city});
    return id;
  }

  Future<void> update({
    required String userId,
    required String fullName,
    required String phone,
    required String? universityId,
  }) async {
    await _db
        .from('profiles')
        .update({
          'full_name': fullName.trim().replaceAll(RegExp(r'\s+'), ' '),
          'phone': normalizePhone(phone),
          'university_id': universityId,
        })
        .eq('id', userId);
  }

  /// Uploads a JPEG to the public avatars bucket (own folder only, storage
  /// policy) and saves its address on the profile.
  Future<String> uploadAvatar({required String userId, required Uint8List jpeg}) async {
    final path = '$userId/avatar-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage
        .from('avatars')
        .uploadBinary(path, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
    final url = _db.storage.from('avatars').getPublicUrl(path);
    await _db.from('profiles').update({'avatar_url': url}).eq('id', userId);
    return url;
  }
}

final profileRepositoryProvider = Provider((ref) => ProfileRepository(ref.watch(supabaseClientProvider)));

/// The logged-in person's profile (null when logged out).
final profileProvider = FutureProvider<Profile?>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(profileRepositoryProvider).fetch(userId);
});

final universitiesProvider = FutureProvider<List<University>>((ref) {
  return ref.watch(profileRepositoryProvider).universities();
});
