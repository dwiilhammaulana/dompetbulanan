import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_theme.dart';
import 'repositories/custody_repository.dart';
import 'repositories/finance_repository.dart';
import 'repositories/gold_repository.dart';
import 'screens/dashboard_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/transactions_screen.dart';
import 'state/finance_controller.dart';
import 'widgets/add_transaction_sheet.dart';

class DompetBulananApp extends StatelessWidget {
  const DompetBulananApp({
    super.key,
    required this.repository,
    required this.custodyRepository,
    required this.goldRepository,
    this.auth,
  });

  final FinanceRepository repository;
  final CustodyRepository custodyRepository;
  final GoldRepository goldRepository;
  final GoTrueClient? auth;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Dompet Bulanan',
    theme: buildAppTheme(),
    locale: const Locale('id', 'ID'),
    supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: auth == null
        ? FinanceShell(
            repository: repository,
            custodyRepository: custodyRepository,
            goldRepository: goldRepository,
          )
        : AuthGate(
            auth: auth!,
            signedInBuilder: (_) => FinanceShell(
              repository: repository,
              custodyRepository: custodyRepository,
              goldRepository: goldRepository,
              auth: auth,
            ),
          ),
  );
}

class FinanceShell extends StatefulWidget {
  const FinanceShell({
    super.key,
    required this.repository,
    required this.custodyRepository,
    required this.goldRepository,
    this.auth,
  });

  final FinanceRepository repository;
  final CustodyRepository custodyRepository;
  final GoldRepository goldRepository;
  final GoTrueClient? auth;

  @override
  State<FinanceShell> createState() => _FinanceShellState();
}

class _FinanceShellState extends State<FinanceShell> {
  late final FinanceController _controller;
  late final Widget _loadedShell;

  @override
  void initState() {
    super.initState();
    _controller = FinanceController(widget.repository)..load();
    _loadedShell = _LoadedFinanceShell(
      controller: _controller,
      custodyRepository: widget.custodyRepository,
      goldRepository: widget.goldRepository,
      auth: widget.auth,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: _loadedShell,
    builder: (context, loadedShell) {
      if (_controller.loading) {
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.primary,
            ),
          ),
        );
      }
      if (_controller.error != null || _controller.data == null) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.storage_rounded,
                        size: 54,
                        color: AppColors.expense,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Data belum dapat dimuat',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _controller.error ??
                            'Terjadi kesalahan yang tidak diketahui.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _controller.load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return loadedShell!;
    },
  );
}

class _LoadedFinanceShell extends StatefulWidget {
  const _LoadedFinanceShell({
    required this.controller,
    required this.custodyRepository,
    required this.goldRepository,
    required this.auth,
  });

  final FinanceController controller;
  final CustodyRepository custodyRepository;
  final GoldRepository goldRepository;
  final GoTrueClient? auth;

  @override
  State<_LoadedFinanceShell> createState() => _LoadedFinanceShellState();
}

class _LoadedFinanceShellState extends State<_LoadedFinanceShell> {
  int _selectedIndex = 0;

  Future<void> _openAddTransaction() =>
      showAddTransactionSheet(context, widget.controller);

  void _selectPage(int index) {
    if (_selectedIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _ActiveControllerPage(
        key: const ValueKey('ringkasan-slot'),
        controller: widget.controller,
        active: _selectedIndex == 0,
        builder: (_) => DashboardScreen(
          key: const PageStorageKey('ringkasan'),
          controller: widget.controller,
          onAddTransaction: _openAddTransaction,
          onSeeTransactions: () => _selectPage(1),
          onSeeReports: () => _selectPage(2),
          onOpenSettings: () => _selectPage(3),
        ),
      ),
      _ActiveControllerPage(
        key: const ValueKey('transaksi-slot'),
        controller: widget.controller,
        active: _selectedIndex == 1,
        builder: (_) => TransactionsScreen(
          key: const PageStorageKey('transaksi'),
          controller: widget.controller,
          onAddTransaction: _openAddTransaction,
          onEditTransaction: (transaction) =>
              showEditTransactionPage(context, widget.controller, transaction),
          onSeeReports: () => _selectPage(2),
        ),
      ),
      _ActiveControllerPage(
        key: const ValueKey('anggaran-slot'),
        controller: widget.controller,
        active: _selectedIndex == 2,
        builder: (_) => ReportsScreen(
          key: const PageStorageKey('anggaran'),
          controller: widget.controller,
        ),
      ),
      _ActiveControllerPage(
        key: const ValueKey('akun-slot'),
        controller: widget.controller,
        active: _selectedIndex == 3,
        builder: (_) => SettingsScreen(
          key: const PageStorageKey('akun'),
          controller: widget.controller,
          custodyRepository: widget.custodyRepository,
          goldRepository: widget.goldRepository,
          onSignOut: widget.auth?.signOut,
        ),
      ),
    ];

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _selectedIndex, children: pages),
      ),
      bottomNavigationBar: _FinanceBottomBar(
        selectedIndex: _selectedIndex,
        onSelected: _selectPage,
        onAddTransaction: _openAddTransaction,
      ),
    );
  }
}

class _ActiveControllerPage extends StatefulWidget {
  const _ActiveControllerPage({
    super.key,
    required this.controller,
    required this.active,
    required this.builder,
  });

  final FinanceController controller;
  final bool active;
  final WidgetBuilder builder;

  @override
  State<_ActiveControllerPage> createState() => _ActiveControllerPageState();
}

class _ActiveControllerPageState extends State<_ActiveControllerPage> {
  Widget? _content;

  @override
  void initState() {
    super.initState();
    if (widget.active) widget.controller.addListener(_handleDataChanged);
  }

  @override
  void didUpdateWidget(covariant _ActiveControllerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller &&
        oldWidget.active == widget.active) {
      return;
    }
    if (oldWidget.active) {
      oldWidget.controller.removeListener(_handleDataChanged);
    }
    if (widget.active) widget.controller.addListener(_handleDataChanged);
  }

  void _handleDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (widget.active) widget.controller.removeListener(_handleDataChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.active) _content = widget.builder(context);
    final content = _content;
    if (content == null) return const SizedBox.shrink();
    return RepaintBoundary(child: content);
  }
}

class _FinanceBottomBar extends StatelessWidget {
  const _FinanceBottomBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.onAddTransaction,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAddTransaction;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const Key('finance-bottom-bar'),
    color: AppColors.nav,
    child: SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      minimum: const EdgeInsets.only(bottom: 4),
      child: BottomAppBar(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        color: AppColors.nav,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        child: Row(
          children: [
            Expanded(
              child: _BottomItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'Ringkasan',
                selected: selectedIndex == 0,
                onTap: () => onSelected(0),
              ),
            ),
            Expanded(
              child: _BottomItem(
                icon: Icons.account_balance_wallet_outlined,
                selectedIcon: Icons.account_balance_wallet_rounded,
                label: 'Transaksi',
                selected: selectedIndex == 1,
                onTap: () => onSelected(1),
              ),
            ),
            SizedBox(
              width: 62,
              child: _AddTransactionButton(onTap: onAddTransaction),
            ),
            Expanded(
              child: _BottomItem(
                icon: Icons.stacked_bar_chart_outlined,
                selectedIcon: Icons.stacked_bar_chart_rounded,
                label: 'Anggaran',
                selected: selectedIndex == 2,
                onTap: () => onSelected(2),
              ),
            ),
            Expanded(
              child: _BottomItem(
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                label: 'Akun',
                selected: selectedIndex == 3,
                onTap: () => onSelected(3),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AddTransactionButton extends StatelessWidget {
  const _AddTransactionButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Tambah transaksi',
    child: Tooltip(
      message: 'Tambah transaksi',
      child: Center(
        child: Material(
          color: AppColors.primary,
          elevation: 2,
          shadowColor: Colors.black54,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: const SizedBox.square(
              dimension: 50,
              child: Icon(Icons.add_rounded, size: 30, color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 30,
      containedInkWell: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: Tween(begin: 0.86, end: 1.0).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: Icon(
              selected ? selectedIcon : icon,
              key: ValueKey(selected),
              size: 25,
              color: selected ? AppColors.ink : AppColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? AppColors.ink : AppColors.muted,
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}
