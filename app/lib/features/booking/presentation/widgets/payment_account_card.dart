import 'package:flutter/material.dart';

import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/booking/presentation/widgets/copy_row.dart';

/// One account to pay into, with copy buttons (PAY-03).
class PaymentAccountCard extends StatelessWidget {
  const PaymentAccountCard({super.key, required this.account});
  final PaymentAccount account;

  @override
  Widget build(BuildContext context) {
    final a = account;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(a.isBank ? Icons.account_balance_outlined : Icons.account_balance_wallet_outlined, size: 20),
                const SizedBox(width: 8),
                Text(a.label, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            CopyRow(label: 'Account title', value: a.accountTitle),
            CopyRow(label: a.numberLabel, value: a.accountNumber),
            if (a.iban?.isNotEmpty == true) CopyRow(label: 'IBAN', value: a.iban!),
          ],
        ),
      ),
    );
  }
}
