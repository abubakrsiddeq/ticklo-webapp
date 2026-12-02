import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/events/data/events_repository.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/society_summary.dart';

/// Societies directory and society pages (same queries as listPublicSocieties
/// and getSocietyPage in web/lib/queries/public.ts).
class SocietiesRepository {
  SocietiesRepository(this._db);
  final SupabaseClient _db;

  Future<List<SocietySummary>> list({String search = '', String? universityId}) async {
    var query = _db
        .from('organizations')
        .select('id, slug, name, logo_url, about, universities ( id, name, short_name, city ), upcoming:events ( id )')
        .eq('status', 'approved')
        .isFilter('deleted_at', null)
        .inFilter('upcoming.status', ['published'])
        .eq('upcoming.visibility', 'public')
        .gte('upcoming.ends_at', DateTime.now().toUtc().toIso8601String());
    final q = cleanSearch(search);
    if (q.isNotEmpty) query = query.ilike('name', '%$q%');
    if (universityId != null) query = query.eq('university_id', universityId);
    final rows = await query.order('name').limit(100);
    final list = rows.map(SocietySummary.fromJson).toList()..sort((a, b) => b.upcomingCount.compareTo(a.upcomingCount));
    return list;
  }

  Future<SocietyPage?> page(String idOrSlug) async {
    final isId = RegExp(r'^[0-9a-f-]{36}$').hasMatch(idOrSlug);
    final org = await _db
        .from('organizations')
        .select('id, slug, name, logo_url, about, social_links, status, universities ( id, name, short_name, city )')
        .eq(isId ? 'id' : 'slug', idOrSlug)
        .eq('status', 'approved')
        .isFilter('deleted_at', null)
        .maybeSingle();
    if (org == null) return null;
    final rows = await _db
        .from('events')
        .select(eventCardSelect)
        .eq('org_id', org['id'] as String)
        .inFilter('status', ['published', 'cancelled'])
        .eq('visibility', 'public')
        .order('starts_at');
    final events = rows.map(EventSummary.fromJson).toList();
    final now = DateTime.now().toUtc();
    final links = <(String, String)>[];
    final social = org['social_links'];
    if (social is Map) {
      const names = {
        'instagram': 'Instagram',
        'linkedin': 'LinkedIn',
        'facebook': 'Facebook',
        'website': 'Website',
        'twitter': 'X',
        'youtube': 'YouTube',
      };
      for (final entry in social.entries) {
        final url = entry.value;
        if (url is String && url.startsWith('http')) {
          links.add((names[entry.key] ?? entry.key.toString(), url));
        }
      }
    }
    return SocietyPage(
      society: SocietySummary.fromJson({...org, 'upcoming': events.where((e) => !e.endsAt.isBefore(now)).toList()}),
      links: links,
      upcoming: events.where((e) => !e.endsAt.isBefore(now)).toList(),
      past: events.where((e) => e.endsAt.isBefore(now)).toList().reversed.toList(),
    );
  }
}

final societiesRepositoryProvider = Provider((ref) => SocietiesRepository(ref.watch(supabaseClientProvider)));
