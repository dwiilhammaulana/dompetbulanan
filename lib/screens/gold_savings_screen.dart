import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/gold_models.dart';
import '../repositories/gold_repository.dart';
import '../state/gold_controller.dart';
import '../widgets/common.dart';

const _goldColor = Color(0xFFE8B84A);
const _goldSurface = Color(0xFF3B3014);

class GoldSavingsScreen extends StatefulWidget {
  const GoldSavingsScreen({super.key, required this.repository});

  final GoldRepository repository;

  @override
  State<GoldSavingsScreen> createState() => _GoldSavingsScreenState();
}

class _GoldSavingsScreenState extends State<GoldSavingsScreen> {
  late final GoldController _controller;

  @override
  void initState() {
    super.initState();
    _controller = GoldController(widget.repository)..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Tabungan emas'),
      ),
      body: _body(),
      bottomNavigationBar: _controller.loading || _controller.error != null
          ? null
          : ColoredBox(
              color: AppColors.surface,
              child: SafeArea(
                top: false,
                maintainBottomViewPadding: true,
                minimum: const EdgeInsets.only(bottom: 4),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () => _openPurchaseForm(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah pembelian emas'),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );

  Widget _body() {
    if (_controller.loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    final error = _controller.error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: AppColors.expense,
              ),
              const SizedBox(height: 14),
              Text(
                'Tabungan emas belum dapat dibuka',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                error,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _controller.load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return PageFrame(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: ListView(
        key: const PageStorageKey('gold-savings-scroll'),
        physics: const BouncingScrollPhysics(),
        children: [
          _GoldSummaryCard(controller: _controller),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Pembelian fisik',
            subtitle: _controller.purchases.isEmpty
                ? 'Belum ada pembelian yang dicatat'
                : '${_controller.purchases.length} keping/perhiasan tercatat',
          ),
          const SizedBox(height: 12),
          if (_controller.purchases.isEmpty)
            const Card(
              child: EmptyState(
                icon: Icons.savings_outlined,
                title: 'Belum ada tabungan emas',
                message:
                    'Catat setiap pembelian emas fisik untuk mengetahui total modal, berat, dan harga per gram.',
              ),
            )
          else
            ..._controller.purchases.map(
              (purchase) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _GoldPurchaseCard(
                  purchase: purchase,
                  onTap: () => _openPurchaseForm(purchase),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openPurchaseForm([GoldPurchase? purchase]) async {
    final result = await Navigator.of(context).push<GoldPurchaseFormResult>(
      MaterialPageRoute(
        builder: (_) => GoldPurchaseFormPage(purchase: purchase),
      ),
    );
    if (result == null || !mounted) return;

    if (result.delete) {
      final confirmed = await confirmAction(
        context,
        title: 'Hapus pembelian emas?',
        message:
            'Catatan pembelian ini akan dihapus dari Tabungan Emas. Saldo dan transaksi utama tidak terpengaruh.',
      );
      if (!confirmed || !mounted || purchase == null) return;
      final error = await _controller.deletePurchase(purchase.id);
      if (mounted) {
        showResultSnackBar(context, error, 'Pembelian emas berhasil dihapus.');
      }
      return;
    }

    final error = purchase == null
        ? await _controller.addPurchase(
            productType: result.productType,
            weightGrams: result.weightGrams,
            totalPrice: result.totalPrice,
            purchaseDate: result.purchaseDate,
          )
        : await _controller.updatePurchase(
            purchase: purchase,
            productType: result.productType,
            weightGrams: result.weightGrams,
            totalPrice: result.totalPrice,
            purchaseDate: result.purchaseDate,
          );
    if (mounted) {
      showResultSnackBar(
        context,
        error,
        purchase == null
            ? 'Pembelian emas berhasil dicatat.'
            : 'Pembelian emas berhasil diperbarui.',
      );
    }
  }
}

class _GoldSummaryCard extends StatelessWidget {
  const _GoldSummaryCard({required this.controller});

  final GoldController controller;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _goldSurface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _goldColor.withValues(alpha: 0.34)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.savings_rounded, color: _goldColor, size: 22),
            SizedBox(width: 9),
            Text(
              'Total modal emas',
              style: TextStyle(
                color: Color(0xFFE7D6A9),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatRupiah(controller.totalInvested),
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontSize: 31,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _GoldMetric(
                label: 'Total emas',
                value: '${_formatGrams(controller.totalWeightGrams)} gram',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _GoldMetric(
                label: 'Rata-rata modal',
                value: '${formatRupiah(controller.averagePricePerGram)} / gr',
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        const Text(
          'Terpisah dari saldo, anggaran, dan transaksi pribadi.',
          style: TextStyle(color: Color(0xFFB9AA82), fontSize: 11),
        ),
      ],
    ),
  );
}

class _GoldMetric extends StatelessWidget {
  const _GoldMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFFB9AA82), fontSize: 10),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _GoldPurchaseCard extends StatelessWidget {
  const _GoldPurchaseCard({required this.purchase, required this.onTap});

  final GoldPurchase purchase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _goldColor.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                purchase.productType == GoldProductType.antam
                    ? Icons.workspace_premium_rounded
                    : Icons.diamond_rounded,
                color: _goldColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${purchase.productType.label} · ${_formatGrams(purchase.weightGrams)} gram',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatDate(purchase.purchaseDate),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 145),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      formatRupiah(purchase.totalPrice),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${formatRupiah(purchase.pricePerGram)} / gram',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: _goldColor),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

class GoldPurchaseFormPage extends StatefulWidget {
  const GoldPurchaseFormPage({super.key, this.purchase});

  final GoldPurchase? purchase;

  @override
  State<GoldPurchaseFormPage> createState() => _GoldPurchaseFormPageState();
}

class _GoldPurchaseFormPageState extends State<GoldPurchaseFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weight;
  late final TextEditingController _price;
  late GoldProductType _productType;
  late DateTime _purchaseDate;

  bool get _editing => widget.purchase != null;

  double get _weightValue => parseDecimalFraction(_weight.text);
  double get _priceValue => parseMoney(_price.text);
  double get _pricePerGram =>
      _weightValue <= 0 ? 0 : _priceValue / _weightValue;

  @override
  void initState() {
    super.initState();
    final purchase = widget.purchase;
    _productType = purchase?.productType ?? GoldProductType.antam;
    _purchaseDate = purchase?.purchaseDate ?? DateTime.now();
    _weight = TextEditingController(
      text: formatDecimalFraction(purchase?.weightGrams ?? 0),
    );
    _price = TextEditingController(
      text: formatDecimal((purchase?.totalPrice ?? 0).round()),
    );
  }

  @override
  void dispose() {
    _weight.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Kembali',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: Text(_editing ? 'Edit pembelian emas' : 'Tambah pembelian emas'),
    ),
    body: PageFrame(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Form(
        key: _formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jenis emas',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<GoldProductType>(
                        segments: const [
                          ButtonSegment(
                            value: GoldProductType.antam,
                            label: Text('Antam'),
                            icon: Icon(Icons.workspace_premium_rounded),
                          ),
                          ButtonSegment(
                            value: GoldProductType.jewelry,
                            label: Text('Perhiasan'),
                            icon: Icon(Icons.diamond_rounded),
                          ),
                        ],
                        selected: {_productType},
                        onSelectionChanged: (value) =>
                            setState(() => _productType = value.first),
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      key: const Key('gold-weight-field'),
                      controller: _weight,
                      autofocus: !_editing,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [
                        DecimalFractionInputFormatter(maximumFractionDigits: 3),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Berat emas',
                        suffixText: 'gram',
                        hintText: 'Contoh: 2',
                      ),
                      onTap: () => _selectZero(_weight, _weightValue),
                      onChanged: (_) => setState(() {}),
                      validator: (value) =>
                          parseDecimalFraction(value ?? '') <= 0
                          ? 'Masukkan berat emas lebih dari nol.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('gold-price-field'),
                      controller: _price,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [
                        ThousandsSeparatorInputFormatter(),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Total harga pembelian',
                        prefixText: 'Rp ',
                      ),
                      onTap: () => _selectZero(_price, _priceValue),
                      onChanged: (_) => setState(() {}),
                      validator: (value) => parseMoney(value ?? '') <= 0
                          ? 'Masukkan harga pembelian lebih dari nol.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: _goldSurface,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calculate_rounded,
                            color: _goldColor,
                            size: 21,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Harga otomatis per gram',
                                  style: TextStyle(
                                    color: Color(0xFFB9AA82),
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${formatRupiah(_pricePerGram)} / gram',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tanggal pembelian',
                          suffixIcon: Icon(Icons.calendar_month_rounded),
                        ),
                        child: Text(
                          formatTransactionDate(_purchaseDate),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_editing) ...[
              const SizedBox(height: 14),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.expense),
                onPressed: () => Navigator.pop(
                  context,
                  GoldPurchaseFormResult.delete(
                    productType: _productType,
                    weightGrams: _weightValue,
                    totalPrice: _priceValue,
                    purchaseDate: _purchaseDate,
                  ),
                ),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Hapus pembelian ini'),
              ),
            ],
          ],
        ),
      ),
    ),
    bottomNavigationBar: ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        maintainBottomViewPadding: true,
        minimum: const EdgeInsets.only(bottom: 4),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _submit,
              child: Text(_editing ? 'Simpan perubahan' : 'Simpan pembelian'),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(1970),
      lastDate: DateTime.now().add(const Duration(days: 366)),
      helpText: 'Pilih tanggal pembelian emas',
    );
    if (selected != null && mounted) {
      setState(() => _purchaseDate = selected);
    }
  }

  void _selectZero(TextEditingController controller, double value) {
    if (value != 0) return;
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(
      context,
      GoldPurchaseFormResult(
        productType: _productType,
        weightGrams: _weightValue,
        totalPrice: _priceValue,
        purchaseDate: _purchaseDate,
      ),
    );
  }
}

class GoldPurchaseFormResult {
  const GoldPurchaseFormResult({
    required this.productType,
    required this.weightGrams,
    required this.totalPrice,
    required this.purchaseDate,
    this.delete = false,
  });

  const GoldPurchaseFormResult.delete({
    required this.productType,
    required this.weightGrams,
    required this.totalPrice,
    required this.purchaseDate,
  }) : delete = true;

  final GoldProductType productType;
  final double weightGrams;
  final double totalPrice;
  final DateTime purchaseDate;
  final bool delete;
}

String _formatGrams(num value) =>
    formatDecimalFraction(value, maximumFractionDigits: 3);
