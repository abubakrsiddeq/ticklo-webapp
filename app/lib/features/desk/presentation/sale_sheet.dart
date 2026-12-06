import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/features/desk/domain/sale_promo.dart';
import 'package:ticklo/features/scanner/presentation/widgets/gate_sale_picker.dart';

/// How a desk sale was paid, and the optional buyer.
class SaleChoice {
  const SaleChoice({required this.method, required this.comp, this.buyerName, this.buyerPhone, this.promoId});
  final String method;
  final bool comp;
  final String? buyerName;
  final String? buyerPhone;
  final String? promoId;
}

/// After scanning a paper ticket: payment method, buyer (optional), free pass.
Future<SaleChoice?> showSaleSheet(
  BuildContext context, {
  required String method,
  String? serial,
  List<SalePromo> promos = const [],
}) => showModalBottomSheet<SaleChoice>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  builder: (_) => Theme(
    data: buildTheme(Brightness.light),
    child: _SaleSheet(method: method, serial: serial, promos: promos),
  ),
);

class _SaleSheet extends StatefulWidget {
  const _SaleSheet({required this.method, this.serial, this.promos = const []});
  final String method;
  final String? serial;
  final List<SalePromo> promos;

  @override
  State<_SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends State<_SaleSheet> {
  late String _method = widget.method;
  bool _comp = false;
  String? _promoId;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _phoneError;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _confirm() {
    final phone = _phone.text.trim();
    if (phone.isNotEmpty && normalizePhone(phone) == null) {
      setState(() => _phoneError = pkPhoneHint);
      return;
    }
    Navigator.pop(
      context,
      SaleChoice(
        method: _method,
        comp: _comp,
        buyerName: _name.text.trim().isEmpty ? null : _name.text.trim(),
        buyerPhone: phone.isEmpty ? null : phone,
        promoId: _comp ? null : _promoId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.serial == null ? 'Sell this paper ticket' : 'Sell ${widget.serial}',
                style: context.text.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'The server checks the ticket when you confirm.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              const FieldLabel('How did they pay?'),
              Row(
                children: [
                  for (final (key, label) in gateSaleMethods) ...[
                    if (key != 'cash') const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: SizedBox(
                          width: double.infinity,
                          child: Text(label, textAlign: TextAlign.center),
                        ),
                        selected: !_comp && _method == key,
                        showCheckmark: false,
                        selectedColor: TickloColors.warning,
                        labelStyle: context.text.labelMedium?.copyWith(
                          color: !_comp && _method == key ? Colors.white : context.colors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setState(() {
                          _method = key;
                          _comp = false;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _comp,
                onChanged: (v) => setState(() {
                  _comp = v;
                  if (v) _promoId = null;
                }),
                title: const Text('Free pass (no payment)'),
              ),
              if (!_comp && widget.promos.isNotEmpty) ...[
                const FieldLabel('Promo code'),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      label: const Text('No promo'),
                      selected: _promoId == null,
                      onSelected: (_) => setState(() => _promoId = null),
                    ),
                    for (final promo in widget.promos)
                      ChoiceChip(
                        label: Text('${promo.code} · ${promo.discountLabel}'),
                        selected: _promoId == promo.id,
                        onSelected: (_) => setState(() => _promoId = promo.id),
                      ),
                  ],
                ),
                for (final promo in widget.promos.where((p) => p.id == _promoId && p.note != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(promo.note!, style: context.text.bodySmall),
                  ),
                const SizedBox(height: 8),
              ],
              const FieldLabel('Buyer (optional)'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(hintText: 'Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(hintText: 'Mobile number', errorText: _phoneError),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: TickloColors.warning),
                onPressed: _confirm,
                child: Text(_comp ? 'Give free pass' : 'Confirm sale'),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}
