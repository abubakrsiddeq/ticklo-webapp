import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/menu_list.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// Settings and help: how updates reach you, WhatsApp help, Contact us,
/// About / Privacy / Terms, log out and account deletion.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _topics = [
    ('booking', 'Help with a booking or ticket'),
    ('society', 'My society / organizer tools'),
    ('problem', 'Report a problem or fraud'),
    ('privacy', 'Privacy or account deletion'),
    ('partnership', 'Bringing TickLO to my university'),
    ('other', 'Something else'),
  ];
  String _topic = 'booking';
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _open(String path) => launchUrl(Env.site(path), mode: LaunchMode.externalApplication);

  Future<void> _send() async {
    if (_message.text.trim().length < 20) {
      setState(() => _error = 'Tell us a little more (at least 20 characters).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final problem = await ref.read(accountRepositoryProvider).contact(topic: _topic, message: _message.text.trim());
    if (!mounted) return;
    setState(() {
      _sending = false;
      _error = problem;
    });
    if (problem == null) {
      _message.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message sent. TickLO replies to your email.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = ref.watch(currentUserProvider) != null;
    return Scaffold(
      appBar: const TAppBar(title: 'Settings and help'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const InfoBanner(
            icon: Icons.mark_email_unread_outlined,
            title: 'Updates come by email',
            body:
                'Payment approvals, event reminders and team decisions go to your email. Open My tickets to see them too.',
          ),
          const SizedBox(height: 12),
          InfoBanner(
            tone: PillTone.success,
            icon: Icons.chat_outlined,
            title: 'Help on WhatsApp',
            body: 'Fast support for tickets and payments.',
            trailing: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(90, 38)),
              onPressed: () => launchUrl(
                Uri.parse(
                  'https://wa.me/923206068300?text=${Uri.encodeComponent('Hi TickLO, I need help with the TickLO app.')}',
                ),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Open chat'),
            ),
          ),
          if (loggedIn) ...[
            const SizedBox(height: 12),
            TCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Contact us', style: context.text.titleMedium),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _topic,
                    isExpanded: true,
                    items: [for (final (v, l) in _topics) DropdownMenuItem(value: v, child: Text(l))],
                    onChanged: (v) => setState(() => _topic = v ?? 'other'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _message,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(hintText: 'Tell us how we can help…'),
                  ),
                  if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 10)],
                  FilledButton(onPressed: _sending ? null : _send, child: Text(_sending ? 'Sending…' : 'Send message')),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          MenuList(
            items: [
              MenuItem(icon: Icons.info_outline, label: 'About TickLO', onTap: () => _open('/about')),
              MenuItem(icon: Icons.privacy_tip_outlined, label: 'Privacy policy', onTap: () => _open('/privacy')),
              MenuItem(icon: Icons.description_outlined, label: 'Terms of service', onTap: () => _open('/terms')),
            ],
          ),
          if (loggedIn) ...[
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () => context.push('${AppRoutes.accountAccess}?tab=0'),
              child: const Text('Log out'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: context.colors.error),
              onPressed: () => context.push('${AppRoutes.accountAccess}?tab=1'),
              child: const Text('Delete my account'),
            ),
          ],
          const SizedBox(height: 12),
          Center(
            child: Text(
              'TickLO by BKR Tech Solutions · completely free for societies',
              style: monoStyle(size: 11, color: context.colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
