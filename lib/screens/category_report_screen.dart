import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/finance_period.dart';
import '../core/formatters.dart';
import '../models/finance_models.dart';
import '../state/finance_controller.dart';
import '../widgets/common.dart';
import '../widgets/finance_charts.dart';

class CategoryReportScreen extends StatefulWidget {
  const CategoryReportScreen({
    super.key,
    required this.controller,
    required this.period,
    required this.onBack,
    this.initialKind = TransactionKind.expense,
  });

  final FinanceController controller;
  final FinancePeriod period;
  final VoidCallback onBack;
  final TransactionKind initialKind;

  @override
  State<CategoryReportScreen> createState() => _CategoryReportScreenState();
}

class _CategoryReportScreenState extends State<CategoryReportScreen> {
  late TransactionKind _kind = widget.initialKind;

  @override
  Widget build(BuildContext context) {
    final reportTransactions = widget.controller.transactionsFor(
      widget.period,
      kind: _kind,
    );
    final categories = widget.controller.categoriesFor(_kind);
    final categoryMap = {
      for (final category in categories) category.id: category,
    };
    final amounts = <String, double>{};
    for (final transaction in reportTransactions) {
      amounts.update(
        transaction.categoryId,
        (value) => value + transaction.amount,
        ifAbsent: () => transaction.amount,
      );
    }
    final entries = amounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = amounts.values.fold<double>(0, (sum, value) => sum + value);
    final monthCount = (widget.period.dayCount / 30.4375).clamp(1.0, 1200.0);
    final average = total / monthCount;
    final accent = _kind == TransactionKind.expense
        ? AppColors.expense
        : AppColors.income;

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Column(
            children: [
              SizedBox(
                height: 58,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back_rounded, size: 29),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Rincian kategori',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    const Icon(Icons.calendar_month_outlined, size: 27),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 35, 16, 13),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${formatDayMonth(widget.period.start)} - ${formatDayMonth(widget.period.end)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Divider(
                height: 1,
                thickness: 0.5,
                color: Color(0xFF292A2D),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 17),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _TotalMetric(
                            label: 'Total',
                            value: total,
                            color: accent,
                          ),
                        ),
                        Expanded(
                          child: _TotalMetric(
                            label: 'Rata-rata bulanan',
                            value: average,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _KindSwitch(
                      kind: _kind,
                      onChanged: (kind) => setState(() => _kind = kind),
                    ),
                    const SizedBox(height: 12),
                    CategoryBreakdownDonutChart(
                      amounts: amounts,
                      categories: categories,
                      total: total,
                      emptyLabel: _kind == TransactionKind.expense
                          ? 'Belum ada pengeluaran pada periode ini.'
                          : 'Belum ada pemasukan pada periode ini.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 1),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'Belum ada data kategori.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                )
              else
                for (final entry in entries)
                  _CategoryAmountRow(
                    category: categoryMap[entry.key],
                    amount: entry.value,
                    color: accent,
                    onTap: () => _showTransactions(
                      entry.key,
                      categoryMap[entry.key],
                      reportTransactions,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  void _showTransactions(
    String categoryId,
    FinanceCategory? category,
    List<FinanceTransaction> source,
  ) {
    final transactions = source
        .where((item) => item.categoryId == categoryId)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
              child: Row(
                children: [
                  if (category != null)
                    CategoryAvatar(category: category, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category?.name ?? 'Kategori lain',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 0.5, color: Color(0xFF292A2D)),
            Expanded(
              child: ListView.builder(
                itemCount: transactions.length,
                itemBuilder: (context, index) {
                  final item = transactions[index];
                  return ListTile(
                    title: Text(
                      item.note.isEmpty ? 'Tanpa catatan' : item.note,
                    ),
                    subtitle: Text(formatDate(item.date)),
                    trailing: Text(
                      formatRupiah(item.amount),
                      style: TextStyle(
                        color: _kind == TransactionKind.expense
                            ? AppColors.expense
                            : AppColors.income,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalMetric extends StatelessWidget {
  const _TotalMetric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 4),
      Text(
        formatRupiah(value),
        style: TextStyle(
          color: color,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.kind, required this.onChanged});
  final TransactionKind kind;
  final ValueChanged<TransactionKind> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFF35363A)),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      children: [
        _KindButton(
          label: 'Pengeluaran',
          selected: kind == TransactionKind.expense,
          onTap: () => onChanged(TransactionKind.expense),
        ),
        _KindButton(
          label: 'Pemasukan',
          selected: kind == TransactionKind.income,
          onTap: () => onChanged(TransactionKind.income),
        ),
      ],
    ),
  );
}

class _KindButton extends StatelessWidget {
  const _KindButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.mint : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  );
}

class _CategoryAmountRow extends StatelessWidget {
  const _CategoryAmountRow({
    required this.category,
    required this.amount,
    required this.color,
    required this.onTap,
  });
  final FinanceCategory? category;
  final double amount;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final safeCategory =
        category ??
        const FinanceCategory(
          id: 'unknown',
          name: 'Kategori lain',
          kind: TransactionKind.expense,
          iconKey: 'other',
          colorHex: '#7A8B84',
        );
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              CategoryAvatar(category: safeCategory, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  safeCategory.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                formatRupiah(amount),
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
