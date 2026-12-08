import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class PaymentMethodLogo extends StatelessWidget {
  final String method;

  const PaymentMethodLogo(this.method, {super.key});

  @override
  Widget build(BuildContext context) {
    final key = method.toLowerCase();
    final asset = switch (key) {
      'gcash' => 'assets/images/payment-gcash.png',
      'maya' => 'assets/images/payment-maya.png',
      'qrph' => 'assets/images/payment-qrph.png',
      _ => null,
    };
    if (asset == null && key != 'card') return const SizedBox.shrink();

    return ExcludeSemantics(
      child: Container(
        width: 72,
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(6),
        ),
        child: asset == null
            ? const Icon(TablerIcons.credit_card, size: 23, color: muted)
            : Image.asset(asset, fit: BoxFit.contain),
      ),
    );
  }
}
