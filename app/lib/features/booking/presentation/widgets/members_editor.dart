import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/booking/domain/team_form.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/booking/presentation/widgets/form_field_input.dart';

/// Members of a team: one card per member with the organizer's member form,
/// "Add member" up to the maximum, remove above the minimum.
class MembersEditor extends StatelessWidget {
  const MembersEditor({
    super.key,
    required this.form,
    required this.members,
    required this.errors,
    required this.min,
    required this.max,
    required this.onChanged,
    this.leadPlays = true,
  });

  final TeamForm form;
  final List<Answers> members;
  final Map<String, String> errors;
  final int min;
  final int max;
  final bool leadPlays;
  final ValueChanged<List<Answers>> onChanged;

  bool _shown(String? field, String? equals, Answers a) {
    if (field == null) return true;
    final v = a[field];
    return v is List ? v.contains(equals) : v == equals;
  }

  @override
  Widget build(BuildContext context) {
    final solo = max <= 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < members.length; i++) ...[
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: context.tokens.successContainer,
                      child: Text('${i + 1}', style: context.text.labelMedium),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        i == 0 && leadPlays
                            ? (solo ? 'You' : 'You (team lead)')
                            : (solo ? 'Participant' : 'Member ${i + 1}'),
                        style: context.text.titleMedium,
                      ),
                    ),
                    if (i > 0 && members.length > min)
                      IconButton(
                        tooltip: 'Remove member ${i + 1}',
                        onPressed: () => onChanged([...members]..removeAt(i)),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final f in form.visibleMember)
                  if (_shown(f.showIfField, f.showIfEquals, members[i])) ...[
                    FormFieldInput(
                      key: ValueKey('m$i-${f.id}-${members.length}'),
                      field: f,
                      value: members[i][f.id],
                      error: errors['m$i-${f.id}'],
                      onChanged: (v) {
                        final next = [...members];
                        final a = <String, Object>{...next[i]};
                        if (v == null) {
                          a.remove(f.id);
                        } else {
                          a[f.id] = v;
                        }
                        next[i] = a;
                        onChanged(next);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (members.length < max)
          OutlinedButton.icon(
            onPressed: () => onChanged([...members, <String, Object>{}]),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Add member'),
          ),
      ],
    );
  }
}
