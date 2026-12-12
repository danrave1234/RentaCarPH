import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/php_format.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/handover_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/booking_repository.dart';

Future<void> _showSheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: child,
        ),
      ),
    );

Future<void> showQrPickupPassSheet(
  BuildContext context,
  Booking booking, [
  BookingRepository? repository,
]) {
  if (repository == null || !booking.hasPickupPass) {
    return _showSheet(context, QrPickupPassSheet(booking));
  }
  // Recheck stale receipts before exposing a pass that may already be used.
  return _showSheet(
    context,
    FutureBuilder<Booking>(
      future: repository.booking(booking.id, force: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Could not verify the pickup pass. Please try again.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return QrPickupPassSheet(snapshot.requireData);
      },
    ),
  );
}

class QrPickupPassSheet extends StatelessWidget {
  const QrPickupPassSheet(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final vehicle = booking.vehicle;
    final code = booking.handoverCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('QR Pickup Pass'),
        if (!booking.hasPickupPass)
          const Text('This pickup pass is no longer valid.')
        else ...[
          Center(child: PickupPassQr('RENTACARPH:${booking.id}:$code')),
          SelectableText(
            code,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 4),
          ),
        ],
        gap,
        Text('Booking Ref: ${booking.reference}'),
        if (vehicle != null) Text('${vehicle.title} · ${vehicle.plate}'),
        Text('Cebu pickup: ${booking.address}'),
        Text('Pickup: ${dateLabel(booking.pickup)} (Cebu)'),
        Text('Return: ${dateLabel(booking.end)} (Cebu)'),
      ],
    );
  }
}

class PickupPassQr extends StatelessWidget {
  const PickupPassQr(this.payload, {super.key});

  final String payload;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Pickup pass QR code',
    image: true,
    child: SizedBox.square(
      dimension: 232,
      child: CustomPaint(
        painter: _QrPainter(
          QrImage(
            QrCode.fromData(
              data: payload,
              errorCorrectLevel: QrErrorCorrectLevel.M,
            ),
          ),
          MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.qr, this.pixelRatio);
  final QrImage qr;
  final double pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final pitch =
        (size.shortestSide * pixelRatio / (qr.moduleCount + 8)).floor() /
        pixelRatio;
    final left =
        ((size.width - pitch * qr.moduleCount) * pixelRatio / 2).round() /
        pixelRatio;
    final top =
        ((size.height - pitch * qr.moduleCount) * pixelRatio / 2).round() /
        pixelRatio;
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = Colors.white);
    paint.color = Colors.black;
    for (var row = 0; row < qr.moduleCount; row++) {
      for (var column = 0; column < qr.moduleCount; column++) {
        if (qr.isDark(row, column)) {
          canvas.drawRect(
            Rect.fromLTWH(
              left + column * pitch,
              top + row * pitch,
              pitch,
              pitch,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) =>
      oldDelegate.qr != qr || oldDelegate.pixelRatio != pixelRatio;
}

class RentalAgreementPdfService {
  static const _files = MethodChannel('ph.rentacar.rentacarph_mobile/files');
  static const _title = 'Cebu Rental Agreement & Receipt';
  static const _terms = [
    'Only drivers approved by the vendor with a valid license may drive. Follow Philippine traffic laws and the agreed travel area. Obtain vendor approval before taking the vehicle off Cebu island.',
    'Inspect the vehicle together at pickup and return. Record existing damage, fuel level and odometer readings.',
    'Return the vehicle at the agreed time and location with the agreed fuel level. Request extensions before the scheduled return.',
    'Report accidents, damage or breakdowns promptly to the vendor and contact local authorities when required. Traffic fines, tolls, fuel and damage follow the agreed booking and CDW terms.',
  ];
  static const _signatures = [
    'Renter signature / date',
    'Vendor representative signature / date',
  ];

  static List<(String, List<String>)> _sections(
    Booking booking,
    Payment? payment,
    List<BookingHandover> handovers,
  ) {
    final vehicle = booking.vehicle;
    String amount(double value) => 'PHP ${value.toStringAsFixed(2)}';
    return [
      (
        'Booking',
        [
          'Booking Ref: ${booking.reference}',
          if (booking.hasPickupPass) 'Handover Code: ${booking.handoverCode}',
          if (payment != null) ...[
            'Payment Ref: ${payment.reference}',
            'Payment Method: ${methodLabel(payment.method)}',
            'Payment Status: ${pretty(payment.status)}',
            if (payment.isRefunded) ...[
              'Refund amount: ${amount(payment.refundAmount)}',
              if (payment.refundedAt != null)
                'Refunded: ${dateLabel(payment.refundedAt!)} (Cebu)',
            ],
          ],
        ],
      ),
      (
        'Vehicle and rental schedule',
        [
          if (vehicle != null) ...[
            '${vehicle.year} ${vehicle.title} | Plate: ${vehicle.plate}',
            '${vehicle.category} | ${vehicle.transmission} | ${vehicle.fuel} | ${vehicle.seats} seats',
            'Rental partner: ${vehicle.vendor}',
          ],
          'Pickup: ${dateLabel(booking.pickup)} (Cebu, UTC+8)',
          booking.address,
          'Return: ${dateLabel(booking.end)} (Cebu, UTC+8)',
          booking.returnAddress,
        ],
      ),
      (
        'Itemized charges',
        [
          'Subtotal: ${amount(booking.subtotal)}',
          'CDW: ${amount(booking.cdwAmount)}',
          'Service Fee: ${amount(booking.serviceFee)}',
          'Total: ${amount(booking.total)}',
        ],
      ),
      if (handovers.isNotEmpty)
        (
          'Handover summary',
          [
            for (final row in handovers) ...[
              '${pretty(row.stage)} | Fuel: ${row.fuelLevel} | ${row.odometerKm} km | ${row.photoUrls.length} photos',
              'Recorded by ${row.recordedRole}${row.acknowledgedByRenter ? ' | Acknowledged by renter' : ''}',
              if (row.conditionNotes.isNotEmpty) row.conditionNotes,
            ],
          ],
        ),
      (
        'Cebu rental terms',
        [for (var i = 0; i < _terms.length; i++) '${i + 1}. ${_terms[i]}'],
      ),
    ];
  }

  static Future<Uint8List> buildBytes(
    Booking booking, {
    Payment? payment,
    List<BookingHandover> handovers = const [],
  }) async {
    final document = pw.Document(title: _title, author: 'RentaCarPH Cebu');
    final (regular, medium) = await (
      rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'),
      rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'),
    ).wait;
    final sections = _sections(booking, payment, handovers);
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: pw.Font.ttf(regular),
          bold: pw.Font.ttf(medium),
        ),
        margin: const pw.EdgeInsets.all(36),
        header: (_) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 12),
          child: pw.Text(
            'RentaCarPH Cebu',
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.red900,
            ),
          ),
        ),
        build: (_) => [
          pw.Header(level: 0, text: _title),
          for (final (heading, lines) in sections) ...[
            pw.Header(level: 1, text: heading),
            for (final line in lines)
              pw.Paragraph(
                text: line,
                margin: const pw.EdgeInsets.only(bottom: 4),
              ),
          ],
          pw.SizedBox(height: 28),
          pw.Row(
            children: [
              for (final signature in _signatures)
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.only(right: 24),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [pw.Divider(), pw.Text(signature)],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<void> open(
    BuildContext context,
    BookingRepository repository,
    Booking booking, {
    Payment? payment,
  }) async {
    final (receipt, handovers) = await (
      payment != null
          ? Future.value(payment)
          : _optional(() => repository.payment(booking.id, force: true)),
      _optional(() => repository.handovers(booking.id)),
    ).wait;
    final records = handovers ?? const <BookingHandover>[];
    try {
      final bytes = await buildBytes(
        booking,
        payment: receipt,
        handovers: records,
      );
      final directory = Directory(
        '${(await getTemporaryDirectory()).path}/agreements',
      );
      await directory.create(recursive: true);
      final reference = booking.reference.replaceAll(
        RegExp(r'[^A-Za-z0-9._-]'),
        '_',
      );
      final file = await File('${directory.path}/RentaCarPH-$reference.pdf')
          .writeAsBytes(bytes);
      await _files.invokeMethod<void>('openPdf', {'path': file.path});
      return;
    } on MissingPluginException {
      // Use the agreement preview when the platform has no files channel.
    } on PlatformException {
      // An installed PDF viewer may be unavailable.
    } on FileSystemException {
      // The same agreement remains available without temporary storage.
    }
    if (!context.mounted) return;
    await _showSheet(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('RentaCarPH Cebu'),
          Text(_title, style: Theme.of(context).textTheme.titleLarge),
          for (final (heading, lines) in _sections(
            booking,
            receipt,
            records,
          )) ...[
            gap,
            Text(heading, style: Theme.of(context).textTheme.titleMedium),
            for (final line in lines) Text(line),
          ],
          for (final signature in _signatures) ...[
            gap,
            const Divider(),
            Text(signature),
          ],
        ],
      ),
    );
  }

  static Future<T?> _optional<T>(Future<T> Function() load) async {
    try {
      return await load();
    } catch (_) {
      return null;
    }
  }
}
