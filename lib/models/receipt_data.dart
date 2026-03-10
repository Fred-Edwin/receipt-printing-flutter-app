class ReceiptItem {
  final String name;
  final int quantity;
  final double unitPrice;
  final double total;

  const ReceiptItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.total,
  });

  factory ReceiptItem.fromJson(Map<String, dynamic> json) {
    return ReceiptItem(
      name: json['name'] as String,
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: (json['unitPrice'] as num).toDouble(),
      total: (json['total'] as num).toDouble(),
    );
  }
}

class ReceiptData {
  final String branchName;
  final String orderNumber;
  final int dailyNumber;
  final String orderDate;
  final String orderTime;
  final String orderType;
  final String? tableNumber;
  final String? waiterName;
  final String? waiterFirstName;
  final String? branchPhone;
  final List<ReceiptItem> items;
  final double subtotal;
  final double deliveryFee;
  final double total;
  final String paymentMethod;
  final String? paidAt;

  const ReceiptData({
    required this.branchName,
    required this.orderNumber,
    required this.dailyNumber,
    required this.orderDate,
    required this.orderTime,
    required this.orderType,
    this.tableNumber,
    this.waiterName,
    this.waiterFirstName,
    this.branchPhone,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentMethod,
    this.paidAt,
  });

  factory ReceiptData.fromJson(Map<String, dynamic> json) {
    return ReceiptData(
      branchName: json['branchName'] as String,
      orderNumber: json['orderNumber'] as String,
      dailyNumber: (json['dailyNumber'] as num).toInt(),
      orderDate: json['orderDate'] as String,
      orderTime: json['orderTime'] as String,
      orderType: json['orderType'] as String,
      tableNumber: json['tableNumber'] as String?,
      waiterName: json['waiterName'] as String?,
      waiterFirstName: json['waiterFirstName'] as String?,
      branchPhone: json['branchPhone'] as String?,
      items: (json['items'] as List<dynamic>)
          .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      subtotal: (json['subtotal'] as num).toDouble(),
      deliveryFee: (json['deliveryFee'] as num? ?? 0).toDouble(),
      total: (json['total'] as num).toDouble(),
      paymentMethod: json['paymentMethod'] as String,
      paidAt: json['paidAt'] as String?,
    );
  }

  static ReceiptData sample() {
    return ReceiptData(
      branchName: 'Nyeri Town',
      orderNumber: 'TEST-001',
      dailyNumber: 42,
      orderDate: _todayDate(),
      orderTime: _currentTime(),
      orderType: 'DINE_IN',
      tableNumber: null,
      waiterName: 'Alice Wanjiru',
      waiterFirstName: 'Alice',
      branchPhone: '0712 345 678',
      items: const [
        ReceiptItem(name: 'Cappuccino', quantity: 2, unitPrice: 350, total: 700),
        ReceiptItem(name: 'Grilled Chicken Sandwich with Extra Cheese', quantity: 1, unitPrice: 850, total: 850),
        ReceiptItem(name: 'Mango Juice', quantity: 3, unitPrice: 200, total: 600),
      ],
      subtotal: 2150,
      deliveryFee: 0,
      total: 2150,
      paymentMethod: 'MPESA',
      paidAt: null,
    );
  }

  static String _todayDate() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _currentTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }
}
