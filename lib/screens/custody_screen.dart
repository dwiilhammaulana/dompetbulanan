import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/custody_models.dart';
import '../repositories/custody_repository.dart';
import '../state/custody_controller.dart';
import '../widgets/common.dart';

class CustodyScreen extends StatefulWidget {
  const CustodyScreen({super.key, required this.repository});

  final CustodyRepository repository;

  @override
  State<CustodyScreen> createState() => _CustodyScreenState();
}

class _CustodyScreenState extends State<CustodyScreen> {
  late final CustodyController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CustodyController(widget.repository)..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addAccount() async {
    final name = await _showNameDialog(context, title: 'Tambah nama');
    if (name == null || !mounted) return;
    final error = await _controller.addAccount(name);
    if (mounted) {
      showResultSnackBar(context, error, 'Nama berhasil ditambahkan.');
    }
  }

  void _openAccount(CustodyAccount account) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            CustodyDetailScreen(controller: _controller, accountId: account.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Uang titipan'),
      actions: [
        IconButton(
          tooltip: 'Tambah nama',
          onPressed: _addAccount,
          icon: const Icon(Icons.person_add_alt_1_rounded),
        ),
      ],
    ),
    body: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.loading) {
          return const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.primary,
            ),
          );
        }
        if (_controller.error != null) {
          return _CustodyError(
            message: _controller.error!,
            onRetry: _controller.load,
          );
        }

        return PageFrame(
          child: ListView(
            key: const PageStorageKey('custody-list'),
            padding: const EdgeInsets.only(bottom: 32),
            physics: const BouncingScrollPhysics(),
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Catatan ini berdiri sendiri dan tidak masuk ke saldo, laporan, atau transaksi pribadi Anda.',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tersimpan sekarang',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(_controller.totalBalance),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _addAccount,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah nama'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_controller.accounts.isEmpty)
                Card(
                  child: EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada uang titipan',
                    message:
                        'Tambahkan nama pemilik, lalu catat uang yang masuk dan keluar.',
                    action: OutlinedButton.icon(
                      onPressed: _addAccount,
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('Tambah nama'),
                    ),
                  ),
                )
              else
                ..._controller.accounts.map(
                  (account) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AccountCard(
                      account: account,
                      balance: _controller.balanceFor(account.id),
                      historyCount: _controller.entriesFor(account.id).length,
                      onTap: () => _openAccount(account),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class CustodyDetailScreen extends StatefulWidget {
  const CustodyDetailScreen({
    super.key,
    required this.controller,
    required this.accountId,
  });

  final CustodyController controller;
  final String accountId;

  @override
  State<CustodyDetailScreen> createState() => _CustodyDetailScreenState();
}

enum _AccountAction { rename, delete }

class _CustodyDetailScreenState extends State<CustodyDetailScreen> {
  CustodyController get _controller => widget.controller;

  Future<void> _addEntry(CustodyEntryKind initialKind) async {
    final result = await showDialog<_EntryDialogResult>(
      context: context,
      builder: (_) => _EntryDialog(initialKind: initialKind),
    );
    if (result == null || !mounted) return;
    final error = await _controller.addEntry(
      accountId: widget.accountId,
      kind: result.kind,
      amount: result.amount,
      note: result.note,
    );
    if (mounted) {
      showResultSnackBar(context, error, 'Riwayat berhasil ditambahkan.');
    }
  }

  Future<void> _editEntry(CustodyEntry entry) async {
    final result = await showDialog<_EntryDialogResult>(
      context: context,
      builder: (_) => _EntryDialog(initialKind: entry.kind, entry: entry),
    );
    if (result == null || !mounted) return;
    if (result.delete) {
      final confirmed = await confirmAction(
        context,
        title: 'Hapus riwayat?',
        message: 'Catatan ${entry.kind.label.toLowerCase()} ini akan dihapus.',
      );
      if (!confirmed || !mounted) return;
      final error = await _controller.deleteEntry(entry.id);
      if (mounted) {
        showResultSnackBar(context, error, 'Riwayat berhasil dihapus.');
      }
      return;
    }
    final error = await _controller.updateEntry(
      entry: entry,
      kind: result.kind,
      amount: result.amount,
      note: result.note,
    );
    if (mounted) {
      showResultSnackBar(context, error, 'Riwayat berhasil diperbarui.');
    }
  }

  Future<void> _handleAccountAction(
    _AccountAction action,
    CustodyAccount account,
  ) async {
    if (action == _AccountAction.rename) {
      final name = await _showNameDialog(
        context,
        title: 'Ubah nama',
        initialValue: account.name,
      );
      if (name == null || !mounted) return;
      final error = await _controller.updateAccount(account, name);
      if (mounted) {
        showResultSnackBar(context, error, 'Nama berhasil diperbarui.');
      }
      return;
    }

    final confirmed = await confirmAction(
      context,
      title: 'Hapus ${account.name}?',
      message:
          'Nama dan seluruh riwayat uang titipannya akan dihapus permanen.',
    );
    if (!confirmed || !mounted) return;
    final error = await _controller.deleteAccount(account.id);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
      showResultSnackBar(context, null, 'Data titipan berhasil dihapus.');
    } else {
      showResultSnackBar(context, error, '');
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final account = _controller.accountById(widget.accountId);
      if (account == null) {
        return const Scaffold(
          body: Center(child: Text('Data titipan tidak ditemukan.')),
        );
      }
      final entries = _controller.entriesFor(account.id);
      return Scaffold(
        appBar: AppBar(
          title: Text(account.name),
          actions: [
            PopupMenuButton<_AccountAction>(
              onSelected: (value) => _handleAccountAction(value, account),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _AccountAction.rename,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_rounded),
                    title: Text('Ubah nama'),
                  ),
                ),
                PopupMenuItem(
                  value: _AccountAction.delete,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.expense,
                    ),
                    title: Text('Hapus data'),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: PageFrame(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            physics: const BouncingScrollPhysics(),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Saldo titipan',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              formatRupiah(_controller.balanceFor(account.id)),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _addEntry(CustodyEntryKind.deposit),
                      icon: const Icon(Icons.south_west_rounded),
                      label: const Text('Uang masuk'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _addEntry(CustodyEntryKind.withdrawal),
                      icon: const Icon(Icons.north_east_rounded),
                      label: const Text('Uang keluar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('Riwayat', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              if (entries.isEmpty)
                const Card(
                  child: EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum ada riwayat',
                    message: 'Catat uang yang dititipkan atau dikembalikan.',
                  ),
                )
              else
                ..._historyGroups(entries, _editEntry),
            ],
          ),
        ),
      );
    },
  );
}

List<Widget> _historyGroups(
  List<CustodyEntry> entries,
  ValueChanged<CustodyEntry> onTap,
) {
  final groups = <DateTime, List<CustodyEntry>>{};
  for (final entry in entries) {
    final day = DateTime(entry.date.year, entry.date.month, entry.date.day);
    groups.putIfAbsent(day, () => []).add(entry);
  }
  return [
    for (final group in groups.entries) ...[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 7),
        child: Text(
          formatDayHeader(group.key),
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Card(
        child: Column(
          children: [
            for (var index = 0; index < group.value.length; index++) ...[
              _HistoryRow(entry: group.value[index], onTap: onTap),
              if (index < group.value.length - 1)
                const Divider(
                  height: 1,
                  thickness: 0.5,
                  color: AppColors.border,
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 4),
    ],
  ];
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.balance,
    required this.historyCount,
    required this.onTap,
  });

  final CustodyAccount account;
  final double balance;
  final int historyCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$historyCount riwayat',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRupiah(balance),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                const Text(
                  'Lihat riwayat',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.onTap});

  final CustodyEntry entry;
  final ValueChanged<CustodyEntry> onTap;

  @override
  Widget build(BuildContext context) {
    final incoming = entry.kind == CustodyEntryKind.deposit;
    final color = incoming ? AppColors.income : AppColors.expense;
    return InkWell(
      onTap: () => onTap(entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                size: 19,
                color: color,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.kind.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (entry.note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      entry.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
            Text(
              '${incoming ? '+' : '-'}${formatRupiah(entry.amount)}',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({required this.initialKind, this.entry});

  final CustodyEntryKind initialKind;
  final CustodyEntry? entry;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late CustodyEntryKind _kind;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
    _amount = TextEditingController(
      text: formatDecimal(widget.entry?.amount.round() ?? 0),
    );
    _note = TextEditingController(text: widget.entry?.note ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.entry == null ? 'Catat uang titipan' : 'Ubah riwayat'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<CustodyEntryKind>(
              segments: const [
                ButtonSegment(
                  value: CustodyEntryKind.deposit,
                  label: Text('Masuk'),
                  icon: Icon(Icons.south_west_rounded),
                ),
                ButtonSegment(
                  value: CustodyEntryKind.withdrawal,
                  label: Text('Keluar'),
                  icon: Icon(Icons.north_east_rounded),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (value) =>
                  setState(() => _kind = value.first),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
              ),
              onTap: () {
                if (parseMoney(_amount.text) == 0) {
                  _amount.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _amount.text.length,
                  );
                }
              },
              validator: (value) => parseMoney(value ?? '') <= 0
                  ? 'Masukkan nominal lebih dari nol.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Contoh: dititipkan tunai',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      if (widget.entry != null)
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.expense),
          onPressed: () => Navigator.pop(
            context,
            _EntryDialogResult(
              kind: _kind,
              amount: parseMoney(_amount.text),
              note: _note.text,
              delete: true,
            ),
          ),
          child: const Text('Hapus'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            _EntryDialogResult(
              kind: _kind,
              amount: parseMoney(_amount.text),
              note: _note.text.trim(),
            ),
          );
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _EntryDialogResult {
  const _EntryDialogResult({
    required this.kind,
    required this.amount,
    required this.note,
    this.delete = false,
  });

  final CustodyEntryKind kind;
  final double amount;
  final String note;
  final bool delete;
}

class _CustodyError extends StatelessWidget {
  const _CustodyError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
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
            'Uang titipan belum dapat dibuka',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

Future<String?> _showNameDialog(
  BuildContext context, {
  required String title,
  String initialValue = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, initialValue: initialValue),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initialValue});

  final String title;
  final String initialValue;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    Navigator.pop(context, _name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Nama pemilik uang',
          hintText: 'Contoh: Budi',
        ),
        validator: (value) =>
            (value ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
        onFieldSubmitted: (_) => _submit(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Simpan')),
    ],
  );
}
