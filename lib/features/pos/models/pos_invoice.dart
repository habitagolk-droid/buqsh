class PosInvoice {
  final int? id;
  final String invoiceNumber;
  final String amount;
  final String currencyCode;
  final String status;
  final String merchantName;
  final String? terminalName;
  final String? cashierName;
  final String? expiresAt;
  final String? receiptNumber;
  final int? transactionId;
  final String? paidAt;

  const PosInvoice({
    this.id,
    required this.invoiceNumber,
    required this.amount,
    required this.currencyCode,
    required this.status,
    required this.merchantName,
    this.terminalName,
    this.cashierName,
    this.expiresAt,
    this.receiptNumber,
    this.transactionId,
    this.paidAt,
  });

  String get invoiceCode => invoiceNumber;
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isPaid => status.toLowerCase() == 'paid';

  factory PosInvoice.fromJson(Map<String, dynamic> json) {
    return PosInvoice(
      id: int.tryParse((json['id'] ?? '').toString()),
      invoiceNumber: (json['invoice_number'] ?? json['invoice_code'] ?? '')
          .toString(),
      amount: (json['amount'] ?? '0').toString(),
      currencyCode: (json['currency_code'] ?? 'YER').toString().toUpperCase(),
      status: (json['status'] ?? 'unknown').toString().toLowerCase(),
      merchantName: (json['merchant_name'] ?? 'تاجر بقش').toString(),
      terminalName: json['terminal_name']?.toString(),
      cashierName: json['cashier_name']?.toString(),
      expiresAt: json['expires_at']?.toString(),
      receiptNumber: json['receipt_number']?.toString(),
      transactionId: int.tryParse((json['transaction_id'] ?? '').toString()),
      paidAt: json['paid_at']?.toString(),
    );
  }
}
