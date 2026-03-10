import 'receipt_data.dart';

enum PrintJobStatus { pending, printing, completed, failed }

class PrintJob {
  final String id;
  final String orderId;
  final PrintJobStatus status;
  final ReceiptData receiptData;
  final DateTime createdAt;
  final String receiptType;
  final int copies;

  const PrintJob({
    required this.id,
    required this.orderId,
    required this.status,
    required this.receiptData,
    required this.createdAt,
    this.receiptType = 'RECEIPT',
    this.copies = 1,
  });

  factory PrintJob.fromJson(Map<String, dynamic> json) {
    return PrintJob(
      id: json['id'] as String,
      orderId: json['orderId'] as String,
      status: _parseStatus(json['status'] as String),
      receiptData: ReceiptData.fromJson(
        json['receiptData'] as Map<String, dynamic>,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      receiptType: json['receiptType'] as String? ?? 'RECEIPT',
      copies: (json['copies'] as num?)?.toInt() ?? 1,
    );
  }

  static PrintJobStatus _parseStatus(String s) {
    switch (s.toUpperCase()) {
      case 'PRINTING':
        return PrintJobStatus.printing;
      case 'COMPLETED':
        return PrintJobStatus.completed;
      case 'FAILED':
        return PrintJobStatus.failed;
      default:
        return PrintJobStatus.pending;
    }
  }

  bool get isStale {
    final age = DateTime.now().difference(createdAt);
    return age.inHours >= 24;
  }
}

class PrintLogEntry {
  final String jobId;
  final String orderNumber;
  final DateTime timestamp;
  final bool success;
  final String? failureReason;

  const PrintLogEntry({
    required this.jobId,
    required this.orderNumber,
    required this.timestamp,
    required this.success,
    this.failureReason,
  });
}
