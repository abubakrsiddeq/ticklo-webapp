/// A society's bank account or wallet that students pay into (PAY-03).
/// Money goes straight to the society, never through TickLO.
class PaymentAccount {
  const PaymentAccount({
    required this.id,
    required this.kind,
    required this.bankName,
    required this.accountTitle,
    required this.accountNumber,
    required this.iban,
  });

  final String id;

  /// bank, jazzcash, easypaisa or wallet (another wallet, its name in bankName; D-127)
  final String kind;
  final String? bankName;
  final String accountTitle;
  final String accountNumber;
  final String? iban;

  bool get isBank => kind == 'bank';

  /// Same as accountLabel in web/lib/payments/accounts.ts.
  String get label => switch (kind) {
    'bank' => bankName?.isNotEmpty == true ? bankName! : 'Bank account',
    'jazzcash' => 'JazzCash',
    'easypaisa' => 'Easypaisa',
    'wallet' => bankName?.isNotEmpty == true ? bankName! : 'Mobile wallet',
    _ => kind,
  };

  String get numberLabel => switch (kind) {
    'bank' => 'Account number',
    'wallet' => 'Wallet / mobile number',
    _ => 'Mobile number',
  };

  factory PaymentAccount.fromRow(Map<String, dynamic> row) => PaymentAccount(
    id: row['id'] as String,
    kind: row['kind'] as String,
    bankName: row['bank_name'] as String?,
    accountTitle: row['account_title'] as String? ?? '',
    accountNumber: row['account_number'] as String? ?? '',
    iban: row['iban'] as String?,
  );
}
