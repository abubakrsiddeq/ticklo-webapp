import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';

/// A society account to pay into: name, title, number (and IBAN) with Copy.
class PaymentAccountCard extends StatelessWidget {
  const PaymentAccountCard({super.key, required this.account});
  final PaymentAccount account;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final number = a.isBank && (a.iban?.isNotEmpty ?? false) ? a.iban! : a.accountNumber;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.label, style: context.text.titleMedium)),
              CopyChip(value: number, label: a.isBank && (a.iban?.isNotEmpty ?? false) ? 'Copy IBAN' : 'Copy'),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Account title: ${a.accountTitle}',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(10)),
            child: SelectableText(_spaced(number), style: monoStyle(size: 15, weight: FontWeight.w600)),
          ),
          if (a.isBank && (a.iban?.isNotEmpty ?? false) && a.accountNumber.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Account number: ${a.accountNumber}',
                    style: monoStyle(size: 13, color: context.colors.onSurfaceVariant),
                  ),
                ),
                CopyChip(value: a.accountNumber),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// IBANs read easier in groups of four.
  static String _spaced(String v) {
    if (!RegExp(r'^[A-Z]{2}\d{2}').hasMatch(v)) return v;
    return RegExp('.{1,4}').allMatches(v.replaceAll(' ', '')).map((m) => m.group(0)).join(' ');
  }
}
