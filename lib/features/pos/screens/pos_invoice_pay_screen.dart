import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:six_cash/features/camera_verification/screens/camera_screen.dart';
import 'package:six_cash/features/pos/controllers/pos_controller.dart';
import 'package:six_cash/features/pos/models/pos_invoice.dart';
import 'package:six_cash/features/pos/services/pos_api_service.dart';
import 'package:six_cash/helper/custom_snackbar_helper.dart';
import 'package:six_cash/util/dimensions.dart';
import 'package:six_cash/util/styles.dart';

class PosInvoicePayScreen extends StatefulWidget {
  const PosInvoicePayScreen({Key? key}) : super(key: key);

  @override
  State<PosInvoicePayScreen> createState() => _PosInvoicePayScreenState();
}

class _PosInvoicePayScreenState extends State<PosInvoicePayScreen> {
  final TextEditingController _codeController = TextEditingController();
  static const Color _primary = Color(0xFF004D40);
  static const Color _accent = Color(0xFFD4E157);

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<PosController>()) {
      Get.put(PosController(posApiService: PosApiService(apiClient: Get.find())));
    }
    final argument = Get.arguments;
    if (argument is String && argument.trim().isNotEmpty) {
      _codeController.text = argument.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final ok = await Get.find<PosController>().lookupInvoice(_codeController.text);
    if (!mounted) return;
    if (!ok) {
      showCustomSnackBarHelper(
        Get.find<PosController>().invoiceErrorMessage ?? 'تعذر العثور على الفاتورة',
        isError: true,
      );
    }
  }

  Future<void> _scanInvoiceCode() async {
    try {
      final result = await Get.to(
        () => const CameraScreen(
          fromEditProfile: false,
          isBarCodeScan: true,
          isHome: false,
        ),
      );
      if (!mounted || result is! String || result.trim().isEmpty) return;
      _codeController.text = result.trim();
      await _lookup();
    } catch (_) {
      if (mounted) showCustomSnackBarHelper('تعذر فتح ماسح QR', isError: true);
    }
  }

  Future<void> _confirm(PosInvoice invoice) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد دفع الفاتورة'),
        content: Text('ستدفع ${invoice.amount} ${invoice.currencyCode} إلى ${invoice.merchantName}. لا تؤكد إلا إذا كانت بيانات الفاتورة صحيحة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('مراجعة لاحقاً')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('متابعة إلى المصادقة')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final ok = await Get.find<PosController>().confirmInvoice();
    if (!mounted) return;
    if (ok) {
      showCustomSnackBarHelper('تم دفع الفاتورة بنجاح', isError: false);
    } else {
      showCustomSnackBarHelper(
        Get.find<PosController>().invoiceErrorMessage ?? 'تعذر إتمام الدفع',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _primary,
        title: Text('دفع فاتورة التاجر', style: rubikMedium.copyWith(color: Colors.white)),
        centerTitle: true,
      ),
      body: GetBuilder<PosController>(
        builder: (controller) => ListView(
          padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
          children: [
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('أدخل رمز الفاتورة الذي أعطاك إياه التاجر', style: rubikSemiBold.copyWith(fontSize: Dimensions.fontSizeDefault)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]'))],
                      decoration: InputDecoration(
                        hintText: 'INV-YYMMDD-XXXXXXXXXXXX',
                        prefixIcon: const Icon(Icons.receipt_long_rounded),
                        suffixIcon: IconButton(
                          tooltip: 'مسح رمز الفاتورة',
                          onPressed: _scanInvoiceCode,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: controller.isLoading ? null : _lookup,
                        style: ElevatedButton.styleFrom(backgroundColor: _primary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: controller.isLoading
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('معاينة الفاتورة'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (controller.invoicePreview case final PosInvoice invoice) ...[
              const SizedBox(height: 16),
              _previewCard(invoice),
              if (invoice.isPending) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: controller.isLoading ? null : () => _confirm(invoice),
                    icon: const Icon(Icons.lock_outline_rounded),
                    label: Text('تأكيد الدفع من حسابي', style: rubikBold),
                    style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: _primary, padding: const EdgeInsets.symmetric(vertical: 15)),
                  ),
                ),
                const SizedBox(height: 8),
                Text('سيطلب التطبيق المصادقة قبل إرسال أمر الدفع إلى الخادم.', textAlign: TextAlign.center, style: rubikRegular.copyWith(color: Colors.grey[700])),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _previewCard(PosInvoice invoice) {
    final paid = invoice.isPaid;
    final expired = invoice.status == 'expired' || invoice.status == 'cancelled';
    final color = paid ? Colors.green : expired ? Colors.redAccent : _primary;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(paid ? Icons.check_circle : expired ? Icons.error_outline : Icons.storefront, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(paid ? 'مدفوعة' : expired ? 'غير قابلة للدفع' : 'راجع بيانات الفاتورة', style: rubikBold.copyWith(color: color))),
            ]),
            const Divider(height: 24),
            _detail('التاجر', invoice.merchantName),
            if ((invoice.terminalName ?? '').isNotEmpty) _detail('نقطة البيع', invoice.terminalName!),
            if ((invoice.cashierName ?? '').isNotEmpty) _detail('الكاشير', invoice.cashierName!),
            const SizedBox(height: 12),
            Text('${invoice.amount} ${invoice.currencyCode}', style: rubikBold.copyWith(fontSize: 28, color: _primary)),
            const SizedBox(height: 8),
            _detail('رمز الفاتورة', invoice.invoiceCode),
            if (invoice.expiresAt != null) _detail('صالحة حتى', invoice.expiresAt!),
            if (paid && (invoice.receiptNumber ?? '').isNotEmpty) _detail('رقم الإيصال', invoice.receiptNumber!),
            const SizedBox(height: 10),
            Text('تأكد من اسم التاجر والمبلغ والعملة قبل التأكيد.', style: rubikRegular.copyWith(color: Colors.grey[700])),
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 105, child: Text(label, style: rubikRegular.copyWith(color: Colors.grey[700]))),
          Expanded(child: SelectableText(value, style: rubikMedium)),
        ]),
      );
}
