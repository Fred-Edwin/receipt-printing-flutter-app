import 'dart:typed_data';
import '../models/receipt_data.dart';

class PrinterService {
  static const int _w = 48; // 80mm paper — 48 chars per line

  // ── ESC/POS commands ──────────────────────────────────────────────────────
  static const List<int> _init        = [0x1B, 0x40];
  static const List<int> _alignCenter = [0x1B, 0x61, 0x01];
  static const List<int> _alignLeft   = [0x1B, 0x61, 0x00];
  static const List<int> _boldOn      = [0x1B, 0x45, 0x01];
  static const List<int> _boldOff     = [0x1B, 0x45, 0x00];
  static const List<int> _feed4       = [0x1B, 0x64, 0x04];
  static const List<int> _cut         = [0x1D, 0x56, 0x01];

  // ── QR code GS ( k sequence ───────────────────────────────────────────────
  static List<int> _buildQrCommands(String url) {
    final data = url.codeUnits;
    final len = data.length + 3;
    final pL = len & 0xFF;
    final pH = (len >> 8) & 0xFF;
    return [
      // Store data in symbol storage
      0x1D, 0x28, 0x6B, pL, pH, 0x31, 0x50, 0x30, ...data,
      // Module size: 4 (medium-large)
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, 0x04,
      // Error correction level M
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, 0x31,
      // Print symbol
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30,
    ];
  }

  // ── Public API ────────────────────────────────────────────────────────────

  Uint8List generateReceipt(ReceiptData data) {
    final buf = <int>[];

    buf.addAll(_init);

    // ── 1. HEADER ─────────────────────────────────────────────────────────
    buf.addAll(_alignCenter);
    buf.addAll(_boldOn);
    buf.addAll(_ln('WENDO COFFEE BISTRO'));
    buf.addAll(_boldOff);
    buf.addAll(_ln(data.branchName));
    if (data.branchPhone != null && data.branchPhone!.isNotEmpty) {
      buf.addAll(_ln('Tel: ${data.branchPhone}'));
    }
    buf.addAll(_ln('=' * _w));

    // ── 2. ORDER INFO ─────────────────────────────────────────────────────
    buf.addAll(_alignLeft);
    buf.addAll(_ln(leftRight('Order #${data.dailyNumber}', _formatOrderType(data.orderType), _w)));
    buf.addAll(_ln(leftRight('Date: ${_formatDate(data.orderDate)}', data.orderTime, _w)));
    final firstName = data.waiterFirstName ?? data.waiterName;
    if (firstName != null && firstName.isNotEmpty) {
      buf.addAll(_ln('Waiter: $firstName'));
    }
    buf.addAll(_ln('-' * _w));

    // ── 3. COLUMN HEADERS ─────────────────────────────────────────────────
    // 32 name | 4 qty | 12 amount = 48
    buf.addAll(_ln('ITEM'.padRight(32) + 'QTY'.padLeft(4) + 'AMOUNT'.padLeft(12)));
    buf.addAll(_ln('-' * _w));

    // ── 4. ITEMS ──────────────────────────────────────────────────────────
    for (final item in data.items) {
      for (final l in _formatItemLines(item.name, item.quantity, item.total)) {
        buf.addAll(_ln(l));
      }
    }
    buf.addAll(_ln('-' * _w));

    // ── 5. TOTALS ─────────────────────────────────────────────────────────
    buf.addAll(_ln(leftRight('Subtotal:', formatAmount(data.subtotal), _w)));
    if (data.deliveryFee > 0) {
      buf.addAll(_ln(leftRight('Delivery Fee:', formatAmount(data.deliveryFee), _w)));
    }
    buf.addAll(_ln('=' * _w));
    buf.addAll(_boldOn);
    buf.addAll(_ln(leftRight('TOTAL:', 'KES ${formatAmount(data.total)}', _w)));
    buf.addAll(_boldOff);
    buf.addAll(_ln('=' * _w));

    // ── 6. PAYMENT ────────────────────────────────────────────────────────
    buf.addAll(_ln('Paid: ${_formatPaymentMethod(data.paymentMethod)}'));

    // ── 7. FOOTER ─────────────────────────────────────────────────────────
    buf.addAll(_ln('-' * _w));
    buf.addAll(_alignCenter);
    buf.addAll(_ln(centerText('Thank you for visiting Wendo!', _w)));
    buf.addAll(_ln(centerText("We'll see you again soon.", _w)));
    buf.addAll(_ln('=' * _w));

    // ── 8. QR CODE ────────────────────────────────────────────────────────
    buf.addAll(_buildQrCommands('https://www.wendoz.co.ke/'));
    buf.addAll(_ln(centerText('Scan to visit wendoz.co.ke', _w)));
    buf.addAll(_alignLeft);
    buf.addAll(_ln('=' * _w));

    // ── 9. FEED AND CUT ───────────────────────────────────────────────────
    buf.addAll(_feed4);
    buf.addAll(_cut);

    return Uint8List.fromList(buf);
  }

  Uint8List generateTestReceipt() => generateReceipt(ReceiptData.sample());

  // ── Formatting helpers (static, testable) ────────────────────────────────

  static String centerText(String text, int width) {
    if (text.length >= width) return text;
    final padding = width - text.length;
    final leftPad = padding ~/ 2;
    final rightPad = padding - leftPad;
    return ' ' * leftPad + text + ' ' * rightPad;
  }

  static String leftRight(String left, String right, int width) {
    final spaces = width - left.length - right.length;
    if (spaces <= 0) {
      final maxLeft = (width - right.length - 1).clamp(0, left.length);
      return '${left.substring(0, maxLeft)} $right';
    }
    return '$left${' ' * spaces}$right';
  }

  static String formatAmount(double amount) {
    final isNeg = amount < 0;
    final abs = amount.abs();
    final intPart = abs.truncate();
    final dec = ((abs - intPart) * 100).round();
    return '${isNeg ? '-' : ''}${_thousandsSep(intPart)}.${dec.toString().padLeft(2, '0')}';
  }

  /// Splits [name] at a word boundary at or before [maxWidth].
  /// Returns [firstLine, remainder] or just [name] if it fits.
  static List<String> wrapItemName(String name, int maxWidth) {
    if (name.length <= maxWidth) return [name];
    int breakAt = maxWidth;
    for (int i = maxWidth - 1; i > 0; i--) {
      if (name[i] == ' ') {
        breakAt = i;
        break;
      }
    }
    return [name.substring(0, breakAt).trimRight(), name.substring(breakAt).trimLeft()];
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  /// Encodes [text] as Latin-1 code units and appends a LF byte.
  List<int> _ln(String text) => [...text.codeUnits, 0x0A];

  /// Builds 1 or 2 formatted item lines.
  /// Column layout: name=32, qty=4, amount=12 → total=48.
  List<String> _formatItemLines(String name, int qty, double total) {
    const nameW = 32;
    final qtyStr = 'x$qty'.padLeft(4);
    final amtStr = formatAmount(total).padLeft(12);

    if (name.length <= nameW) {
      return ['${name.padRight(nameW)}$qtyStr$amtStr'];
    }

    final parts = wrapItemName(name, nameW);
    final firstLine = parts[0].padRight(nameW) + ' ' * 16; // blank qty+amount area

    var remainder = parts[1];
    const indent = '  ';
    const maxRem = 30; // 32 - 2 indent spaces
    if (remainder.length > maxRem) {
      remainder = '${remainder.substring(0, maxRem - 3)}...';
    }
    final secondLine = (indent + remainder).padRight(nameW) + qtyStr + amtStr;

    return [firstLine, secondLine];
  }

  String _formatDate(String isoDate) {
    final p = isoDate.split('-');
    if (p.length != 3) return isoDate;
    return '${p[2]}/${p[1]}/${p[0]}';
  }

  String _formatOrderType(String raw) {
    switch (raw.toUpperCase()) {
      case 'DINE_IN':  return 'Dine In';
      case 'TAKEAWAY': return 'Takeaway';
      case 'DELIVERY': return 'Delivery';
      default:         return raw.replaceAll('_', ' ');
    }
  }

  String _formatPaymentMethod(String raw) {
    switch (raw.toUpperCase()) {
      case 'MPESA': return 'M-PESA';
      case 'CASH':  return 'Cash';
      case 'CARD':  return 'Card';
      default:      return raw;
    }
  }

  static String _thousandsSep(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}
