import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/events/domain/university.dart';

/// What the picker returns: an approved university, or a name and city typed
/// under "Other" (D-057, filed for TickLO to review).
sealed class UniversityChoice {
  const UniversityChoice();
  String get label;
}

class KnownUniversity extends UniversityChoice {
  const KnownUniversity(this.university);
  final University university;
  @override
  String get label => university.labelWithCity;
}

class OtherUniversity extends UniversityChoice {
  const OtherUniversity({required this.name, required this.city});
  final String name;
  final String city;
  @override
  String get label => '$name ($city)';
}

Future<UniversityChoice?> showUniversityPicker(BuildContext context) => showModalBottomSheet<UniversityChoice>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _UniversityPicker(),
);

class _UniversityPicker extends ConsumerStatefulWidget {
  const _UniversityPicker();

  @override
  ConsumerState<_UniversityPicker> createState() => _UniversityPickerState();
}

class _UniversityPickerState extends ConsumerState<_UniversityPicker> {
  String _q = '';
  bool _other = false;
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    super.dispose();
  }

  bool _matches(University u) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [u.name, u.shortName ?? '', u.city ?? ''].any((s) => s.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final unis = ref.watch(universitiesProvider);
    final height = MediaQuery.sizeOf(context).height * 0.8;
    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
        child: _other
            ? _otherForm(context)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Your university', style: context.text.headlineSmall),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: false,
                    decoration: const InputDecoration(
                      hintText: 'Search by name or city',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: unis.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (_, _) => const Center(child: Text('Could not load universities. Check your internet.')),
                      data: (list) {
                        final shown = list.where(_matches).toList();
                        return ListView.separated(
                          itemCount: shown.length + 1,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            if (i == shown.length) {
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.add_circle_outline, color: context.colors.primary),
                                title: const Text('Other: my university is not listed'),
                                onTap: () => setState(() {
                                  _other = true;
                                  _name.text = _q.trim();
                                }),
                              );
                            }
                            final u = shown[i];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(u.labelWithCity, style: context.text.titleSmall),
                              subtitle: u.shortName?.isNotEmpty == true ? Text(u.name) : null,
                              onTap: () => Navigator.pop(context, KnownUniversity(u)),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _otherForm(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(onPressed: () => setState(() => _other = false), icon: const Icon(Icons.arrow_back)),
            Expanded(child: Text('Add your university', style: context.text.headlineSmall)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'TickLO checks new universities before they show on events. Your profile keeps it in the meantime.',
          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        const FieldLabel('Full name of the university'),
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          validator: (v) => (v ?? '').trim().length < 3 ? "Enter your university's full name" : null,
        ),
        const SizedBox(height: 14),
        const FieldLabel('City'),
        TextFormField(
          controller: _city,
          textCapitalization: TextCapitalization.words,
          validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the city of your university' : null,
        ),
        const Spacer(),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, OtherUniversity(name: _name.text.trim(), city: _city.text.trim()));
          },
          child: const Text('Use this university'),
        ),
      ],
    ),
  );
}
