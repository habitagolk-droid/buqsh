import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:six_cash/features/pos/auth/cashier_auth_controller.dart';
import 'package:six_cash/features/pos/controllers/pos_controller.dart';
import 'package:six_cash/features/pos/models/pos_invoice.dart';
import 'package:six_cash/features/pos/services/pos_api_service.dart';
import 'package:six_cash/helper/custom_snackbar_helper.dart';
import 'package:six_cash/util/dimensions.dart';
import 'package:six_cash/util/styles.dart';

class CashierPosSaleScreen extends StatefulWidget {
  const CashierPosSaleScreen({Key? key}) : super(key: key);

  @override
  State<CashierPosSaleScreen> createState() => _CashierPosSaleScreenState();
}

class _CashierPosSaleScreenState extends State<CashierPosSaleScreen> {
  final TextEditingController _amountController = TextEditingController();
  static const Color _primary = Color(0xFF004D40);
  static const Color _accent = Color(0xFFD4E157);

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<PosController>()) {
      Get.put(PosController(posApiService: PosApiService(apiClient: Get.find())));
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _createInvoice() async {
    final amount = _amountController.text.trim().replaceAll(',', '');
    final created = await Get.find<PosController>().createInvoice(amount: amount);
    if (!mounted) return;
    if (created) {
      showCustomSnackBarHelper('تم إنشاء فاتورة معلّقة. اطلب من العميل مراجعتها وتأكيدها.', isError: false);
    } else {
      showCustomSnackBarHelper(
        Get.find<PosController>().invoiceErrorMessage ?? 'تعذر إنشاء الفاتورة',
        isError: true,
      );
    }
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showCustomSnackBarHelper('تم نسخ رمز الفاتورة', isError: false);
  }

  @override
  Widget build(BuildContext context) {
    final session = Get.find<CashierAuthController>().sessionInfo;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _primary,
        title: Text('إنشاء فاتورة POS', style: rubikMedium.copyWith(color: Colors.white)),
        centerTitle: true,
      ),
      body: GetBuilder<PosController>(
        builder: (controller) => ListView(
          padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
          children: [
            _infoCard(
              icon: Icons.storefront_rounded,
              title: session?.merchantName ?? 'التاجر',
              subtitle: '${session?.terminalName ?? 'نقطة البيع'} • ${session?.cashierName ?? 'الكاشير'}',
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المبلغ المطلوب', style: rubikSemiBold.copyWith(fontSize: Dimensions.fontSizeLarge)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}'))],
                      decoration: InputDecoration(
                        suffixText: 'YER',
                        hintText: '0.00',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      style: rubikBold.copyWith(fontSize: 28, color: _primary),
                    ),
                    const SizedBox(height: 10),
                    Text('العملة المتاحة لهذا التدفق حالياً: YER', style: rubikRegular.copyWith(color: Colors.grey[700])),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: controller.isLoading ? null : _createInvoice,
                        icon: controller.isLoading
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.receipt_long_rounded),
                        label: Text('إنشاء فاتورة معلّقة', style: rubikBold),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: _primary,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (controller.createdInvoice case final PosInvoice invoice) ...[
              const SizedBox(height: 16),
              _invoiceCard(invoice),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoCard({required IconData icon, required String title, required String subtitle}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: _primary.withValues(alpha: 0.08), child: Icon(icon, color: _primary)),
        title: Text(title, style: rubikBold.copyWith(color: _primary)),
        subtitle: Text(subtitle, style: rubikRegular),
      ),
    );
  }

  Widget _invoiceCard(PosInvoice invoice) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.hourglass_top_rounded, color: Colors.orange),
              const SizedBox(width: 8),
              Text('بانتظار تأكيد العميل', style: rubikBold.copyWith(color: _primary)),
            ]),
            const SizedBox(height: 14),
            Text('${invoice.amount} ${invoice.currencyCode}', style: rubikBold.copyWith(fontSize: 26, color: _primary)),
            const SizedBox(height: 10),
            Text('رمز الفاتورة', style: rubikRegular.copyWith(color: Colors.grey[700])),
            const SizedBox(height: 6),
            Center(child: QrImageView(data: invoice.invoiceCode, size: 170)),
            const SizedBox(height: 8),
            SelectableText(invoice.invoiceCode, style: rubikBold.copyWith(fontSize: 18, letterSpacing: 1.1)),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => _copyCode(invoice.invoiceCode),
                icon: const Icon(Icons.copy_rounded),
                label: const Text('نسخ الرمز'),
              ),
            ),
            if (invoice.expiresAt != null) Text('تنتهي صلاحية الفاتورة: ${invoice.expiresAt}', style: rubikRegular.copyWith(fontSize: Dimensions.fontSizeSmall, color: Colors.grey[700])),
            const SizedBox(height: 6),
            Text('يعرض العميل الرمز في التطبيق، ثم يراجع اسم التاجر والمبلغ والعملة ويؤكد الدفع من حسابه.', style: rubikRegular.copyWith(color: Colors.grey[700])),
          ],
        ),
      ),
    );
  }
}
