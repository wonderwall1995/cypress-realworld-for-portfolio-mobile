import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/header_credit.dart';
import '../../core/load_failed.dart';
import '../../core/test_id.dart';
import '../transactions/transaction.dart';
import 'loan.dart';
import 'loan_history_dialog.dart';
import 'loans_controller.dart';
import 'repay_loan_dialog.dart';

/// "대출": the user's loan accounts with what is still owed, to repay them, to see what
/// was paid back, and a button to take a new loan.
class LoansPage extends ConsumerWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(loansProvider);
    // Only the names of the products come from it: without them the list still works.
    final options = ref.watch(loanOptionsProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('대출'), actions: const [HeaderCredit()]),
      floatingActionButton: TestId(
        'loan-new',
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/loans/new'),
          icon: const Icon(Icons.add),
          label: const Text('대출 받기'),
        ),
      ),
      body: loans.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => LoadFailed(
          id: 'loan-list-error',
          message: '대출 정보를 불러오지 못했습니다.',
          onRetry: () => ref.invalidate(loansProvider),
        ),
        data: (list) => list.isEmpty
            ? const Center(child: TestId('loan-empty', child: Text('받은 대출이 없습니다')))
            : RefreshIndicator(
                onRefresh: () => ref.read(loansProvider.notifier).refresh(),
                child: TestId(
                  'loan-list',
                  child: ListView.separated(
                    // The last loan can be scrolled clear of the round button.
                    padding: const EdgeInsets.only(bottom: 104),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => _LoanTile(
                      loan: list[i],
                      productName: options?.nameOf(list[i].product) ?? list[i].product,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _LoanTile extends StatelessWidget {
  const _LoanTile({required this.loan, required this.productName});

  final Loan loan;
  final String productName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = loan.createdAt;
    return TestId(
      'loan-item-${loan.id}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TestId(
              'loan-title-${loan.id}',
              child: Text('$productName ${formatUsd(loan.amount)}', style: theme.textTheme.titleMedium),
            ),
            TestId(
              'loan-account-info-${loan.id}',
              child: Text(
                [
                  '${loan.bankName} ${loan.accountNumber}',
                  '연 ${formatRate(loan.annualRateBp)}',
                  '${loan.termMonths}개월',
                  '이자 ${formatUsd(loan.interest)}',
                  if (taken != null) DateFormat('yyyy/MM/dd').format(taken.toLocal()),
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: TestId(
                    'loan-remaining-${loan.id}',
                    child: Text(
                      loan.isRepaid ? '상환 완료' : '남은 상환액 ${formatUsd(loan.remaining)}',
                      style: loan.isRepaid ? TextStyle(color: Colors.green.shade800) : null,
                    ),
                  ),
                ),
                TestId(
                  'loan-history-${loan.id}',
                  child: TextButton(
                    onPressed: () => showLoanHistoryDialog(context, loan),
                    child: const Text('내역'),
                  ),
                ),
                if (!loan.isRepaid)
                  TestId(
                    'loan-repay-${loan.id}',
                    child: OutlinedButton(
                      onPressed: () => showRepayLoanDialog(context, loan),
                      child: const Text('상환'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
