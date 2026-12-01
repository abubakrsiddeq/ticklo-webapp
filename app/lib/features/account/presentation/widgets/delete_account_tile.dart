import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/features/account/data/account_repository.dart';

/// "Delete my account" (AUTH-08, D-106). Same wording as the website.
class DeleteAccountTile extends ConsumerStatefulWidget {
  const DeleteAccountTile({super.key});

  @override
  ConsumerState<DeleteAccountTile> createState() => _DeleteAccountTileState();
}

class _DeleteAccountTileState extends ConsumerState<DeleteAccountTile> {
  bool _busy = false;

  Future<void> _request() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'TickLO will delete your profile. Tickets for upcoming events will stop working. '
          'Records the society needs for payments may be kept as the law requires.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep my account')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Request deletion'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).requestDeletion();
      ref.invalidate(deletionRequestedAtProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request received. TickLO will delete your account and email you.')),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not send the request. Check your internet and try again.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final requestedAt = ref.watch(deletionRequestedAtProvider).value;
    if (requestedAt != null) {
      return const ListTile(
        leading: Icon(Icons.hourglass_top),
        title: Text('Account deletion requested'),
        subtitle: Text('TickLO will process it soon and email you.'),
      );
    }
    return ListTile(
      leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
      title: Text('Delete my account', style: TextStyle(color: theme.colorScheme.error)),
      trailing: _busy ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
      onTap: _busy ? null : _request,
    );
  }
}
