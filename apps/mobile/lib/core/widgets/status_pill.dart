import 'package:material_ui/material_ui.dart';

import 'php_format.dart';

class StatusPill extends StatelessWidget {
  final String status;
  final String? label;
  const StatusPill(this.status, {super.key, this.label});
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status.toLowerCase()) {
      'available' ||
      'confirmed' ||
      'active' ||
      'verified' ||
      'verified vendor' ||
      'paid' ||
      'completed' ||
      'approved' ||
      'resolved' => (const Color(0xffecfdf5), const Color(0xff047857)),
      'ongoing' ||
      'on_rental' ||
      'updated' ||
      'refunded' => (const Color(0xffeff6ff), const Color(0xff1d4ed8)),
      'pending' ||
      'pending_review' ||
      'pending_payment' ||
      'investigating' => (const Color(0xfffffbeb), const Color(0xff92400e)),
      'rejected' ||
      'cancelled' ||
      'open' ||
      'in_maintenance' => (const Color(0xfffef2f2), const Color(0xffb91c1c)),
      _ => (const Color(0xfff1f5f9), const Color(0xff475569)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: .22)),
      ),
      child: Text(
        label ?? pretty(status),
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
