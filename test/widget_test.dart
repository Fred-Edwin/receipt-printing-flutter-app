import 'package:flutter_test/flutter_test.dart';
import 'package:wendo_print_station/services/printer_service.dart';
import 'package:wendo_print_station/models/receipt_data.dart';

void main() {
  group('PrinterService', () {
    final service = PrinterService();

    test('generates non-empty bytes for sample receipt', () {
      final bytes = service.generateTestReceipt();
      expect(bytes.isNotEmpty, true);
    });

    test('generates receipt for full receipt data', () {
      final data = ReceiptData(
        branchName: 'Wendo Coffee Bistro — Kingz',
        orderNumber: 'WCB-0042',
        dailyNumber: 42,
        orderDate: '2026-03-08',
        orderTime: '14:32',
        orderType: 'DINE_IN',
        tableNumber: 'T5',
        waiterName: 'Jane M.',
        items: const [
          ReceiptItem(name: 'Cappuccino', quantity: 2, unitPrice: 300, total: 600),
          ReceiptItem(name: 'Club Sandwich', quantity: 1, unitPrice: 450, total: 450),
        ],
        subtotal: 1050,
        deliveryFee: 0,
        total: 1050,
        paymentMethod: 'CASH',
      );
      final bytes = service.generateReceipt(data);
      expect(bytes.isNotEmpty, true);
    });
  });
}
