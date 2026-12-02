import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/shell_tab_controller.dart';
import '../widgets/widgets.dart';

/// FR-12/FR-13/FR-14 — full transaction history, grouped by month, with
/// search and a credit/debit filter.
class HistoryScreen extends StatefulWidget {
  final bool embedded;

  const HistoryScreen({super.key, this.embedded = false});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

enum _Filter { all, credit, debit }

class _HistoryScreenState extends State<HistoryScreen> {
  List<WalletTransaction> _all = [];
  String _query = '';
  _Filter _filter = _Filter.all;
  bool _hasLoaded = false;
  String? _error;
  bool _offline = false;
  final _searchController = TextEditingController();
  ShellTabController? _tabController;

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.embedded) return;
    final controller = context.read<ShellTabController>();
    if (_tabController != controller) {
      _tabController?.removeListener(_onTabChanged);
      _tabController = controller..addListener(_onTabChanged);
    }
  }

  void _onTabChanged() {
    if (_tabController?.selectedIndex == 1) _load();
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    try {
      final transactions =
          await state.wallet.getTransactions(state.user!.id, limit: 200);
      transactions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (mounted) {
        setState(() {
          _all = transactions;
          _error = null;
          _offline = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not load transactions.';
          _offline = isOfflineLoadError(error);
        });
      }
    } finally {
      if (mounted) setState(() => _hasLoaded = true);
    }
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _offline = false;
    });
    await _load();
  }

  List<WalletTransaction> get _selectedTypeRows {
    return _all.where((transaction) {
      return switch (_filter) {
        _Filter.all => true,
        _Filter.credit => transaction.type == TxType.credit,
        _Filter.debit => transaction.type == TxType.debit,
      };
    }).toList();
  }

  List<WalletTransaction> get _filtered {
    final query = _query.trim().toLowerCase();
    return _selectedTypeRows.where((transaction) {
      return query.isEmpty ||
          transaction.title.toLowerCase().contains(query) ||
          transaction.subtitle.toLowerCase().contains(query) ||
          _amountSearchText(transaction).toLowerCase().contains(query);
    }).toList();
  }

  String _amountSearchText(WalletTransaction transaction) {
    final formatted = fmtPhp(transaction.amount.abs());
    final sign = transaction.type == TxType.credit ? '+' : '-';
    return 'PHP $formatted $formatted $sign$formatted';
  }

  String _statusLabel(TxStatus status) => switch (status) {
        TxStatus.completed => 'Completed',
        TxStatus.pending => 'Pending',
        TxStatus.rejected => 'Rejected',
      };

  DateTime _localDate(DateTime date) => date.toLocal();

  List<Widget> _grouped(
    List<WalletTransaction> transactions,
    String? programName,
  ) {
    final groups = <String, List<WalletTransaction>>{};
    for (final transaction in transactions) {
      final key =
          DateFormat('MMMM yyyy').format(_localDate(transaction.createdAt));
      groups.putIfAbsent(key, () => []).add(transaction);
    }

    return [
      for (var index = 0; index < groups.length; index++) ...[
        Padding(
          padding: EdgeInsets.only(top: index == 0 ? 14 : 12, bottom: 8),
          child: Text(
            groups.keys.elementAt(index).toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.72,
            ),
          ),
        ),
        _monthCard(groups.values.elementAt(index), programName),
      ],
    ];
  }

  Widget _monthCard(
    List<WalletTransaction> transactions,
    String? programName,
  ) {
    return AppCard(
      radius: 22,
      shadow: false,
      backgroundColor: Colors.white,
      borderColor: const Color(0xFFE3E8EF),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          for (var index = 0; index < transactions.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: Color(0xFFEEF1F6)),
            _transactionRow(transactions[index], programName),
          ],
        ],
      ),
    );
  }

  String _transactionCaption(
    WalletTransaction transaction,
    String? programName,
  ) {
    if (transaction.type == TxType.credit) {
      if (programName != null && programName.isNotEmpty) return programName;
      return displayWalletTransactionDetails(transaction.subtitle.trim());
    }

    const cashOutPrefix = 'Cash-out to ';
    if (transaction.title
        .toLowerCase()
        .startsWith(cashOutPrefix.toLowerCase())) {
      final account = transaction.title.substring(cashOutPrefix.length).trim();
      if (account.isNotEmpty) return 'To $account';
    }
    return displayWalletTransactionDetails(transaction.subtitle.trim());
  }

  Widget _transactionRow(
    WalletTransaction transaction,
    String? programName,
  ) {
    final isCredit = transaction.type == TxType.credit;
    final amount = '${isCredit ? '+' : '-'} '
        'PHP ${fmtPhp(transaction.amount.abs())}';
    final statusLabel = _statusLabel(transaction.status);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color:
                  isCredit ? const Color(0xFFE3F6EC) : const Color(0xFFE8F0FB),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(
              isCredit ? AppIcons.arrowDown : Icons.arrow_upward,
              color:
                  isCredit ? const Color(0xFF0F7B4F) : const Color(0xFF1E5AA8),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCredit ? 'Allowance received' : 'Withdraw Allowance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1B2433),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _transactionCaption(transaction, programName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      amount,
                      maxLines: 1,
                      style: TextStyle(
                        color: isCredit
                            ? const Color(0xFF0F7B4F)
                            : const Color(0xFF1B2433),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusLabel,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Color(0xFF5B6678),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryTile({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE3E8EF)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF5B6678),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.66,
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(List<WalletTransaction> transactions) {
    final credits = transactions
        .where((transaction) => transaction.type == TxType.credit)
        .fold<double>(0, (sum, transaction) => sum + transaction.amount.abs());
    final debits = transactions
        .where((transaction) => transaction.type == TxType.debit)
        .fold<double>(0, (sum, transaction) => sum + transaction.amount.abs());

    final receivedCount = transactions
        .where((transaction) => transaction.type == TxType.credit)
        .length;
    final withdrawCount = transactions
        .where((transaction) => transaction.type == TxType.debit)
        .length;
    final left = switch (_filter) {
      _Filter.all => (
          'LOADED RECEIVED',
          '+ PHP ${fmtPhp(credits)}',
          const Color(0xFF0F7B4F),
        ),
      _Filter.credit => (
          'LOADED RECEIVED',
          '+ PHP ${fmtPhp(credits)}',
          const Color(0xFF0F7B4F),
        ),
      _Filter.debit => (
          'LOADED WITHDRAWN',
          '- PHP ${fmtPhp(debits)}',
          const Color(0xFF1B2433),
        ),
    };
    final right = switch (_filter) {
      _Filter.all => (
          'LOADED WITHDRAWN',
          '- PHP ${fmtPhp(debits)}',
          const Color(0xFF1B2433),
        ),
      _Filter.credit => (
          'PAYOUTS LOADED',
          '$receivedCount',
          const Color(0xFF1B2433),
        ),
      _Filter.debit => (
          'WITHDRAWALS LOADED',
          '$withdrawCount',
          const Color(0xFF1B2433),
        ),
    };

    return Row(
      children: [
        Expanded(
          child: _summaryTile(
            label: left.$1,
            value: left.$2,
            valueColor: left.$3,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryTile(
            label: right.$1,
            value: right.$2,
            valueColor: right.$3,
          ),
        ),
      ],
    );
  }

  Widget _emptyCard({
    required String title,
    required String message,
    bool showClear = false,
  }) {
    return SizedBox(
      height: 440,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F0FB),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                AppIcons.receipt,
                color: Color(0xFF1E5AA8),
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF1B2433),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF5B6678),
                fontSize: 14,
              ),
            ),
            if (showClear) ...[
              const SizedBox(height: 14),
              TextButton(
                onPressed: _clearFilters,
                child: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchController.clear();
      _filter = _Filter.all;
    });
  }

  Widget _filterChip(String label, _Filter filter) {
    final selected = _filter == filter;
    return SizedBox(
      height: 40,
      child: ChoiceChip(
        label: SizedBox(
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected
                    ? context.colors.onHeader
                    : context.colors.textBody,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = filter),
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected ? context.colors.brand : context.colors.borderSoft,
        ),
        backgroundColor: context.colors.surface,
        selectedColor: context.colors.brand,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final hasFilters = _query.trim().isNotEmpty || _filter != _Filter.all;
    final programName = context.watch<AppState>().user?.scholarshipName.trim();
    final emptyTitle = switch (_filter) {
      _Filter.all => 'No transactions yet',
      _Filter.credit => 'No allowance received yet',
      _Filter.debit => 'No withdrawals yet',
    };
    final emptyMessage = switch (_filter) {
      _Filter.all => 'Your allowance activity will appear here.',
      _Filter.credit => 'Allowance receipts will appear here.',
      _Filter.debit => 'Withdrawals will appear here.',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 28, 20, 0),
              child: TabTitle(title: 'Transaction history'),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: AppInitialLoadView(
                firstLoadPending: !_hasLoaded,
                skeleton: const TransactionLoadingSkeleton(),
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ClipRect(
                    child: ScrollConfiguration(
                      behavior: const _HistoryScrollBehavior(),
                      child: ListView(
                        clipBehavior: Clip.hardEdge,
                        physics: const ClampingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _summaryCard(_selectedTypeRows),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _filterChip('All', _Filter.all),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child:
                                      _filterChip('Received', _Filter.credit),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _filterChip('Withdraw', _Filter.debit),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                            child: SearchField(
                              controller: _searchController,
                              hintText: 'Search transactions',
                              radius: 16,
                              minHeight: 44,
                              onChanged: (value) =>
                                  setState(() => _query = value),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      icon: Icon(
                                        AppIcons.close,
                                        size: 18,
                                        color: context.colors.textBody,
                                      ),
                                    ),
                            ),
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                              child: ErrorCard(
                                message: _offline
                                    ? 'Check your connection and try again. Your balance and payouts are not changed.'
                                    : _error!,
                                onRetry: _retry,
                                prominent: _all.isEmpty,
                                offline: _offline,
                              ),
                            ),
                          if (_error == null && filtered.isEmpty)
                            _emptyCard(
                              title: _all.isEmpty
                                  ? emptyTitle
                                  : 'No matching transactions',
                              message: _all.isEmpty
                                  ? emptyMessage
                                  : 'Try a different search or transaction type.',
                              showClear: _all.isNotEmpty && hasFilters,
                            )
                          else if (filtered.isNotEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _grouped(filtered, programName),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryScrollBehavior extends MaterialScrollBehavior {
  const _HistoryScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
