import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/load_failed.dart';
import '../../core/test_id.dart';
import '../transactions/transaction.dart';
import 'loan.dart';
import 'loans_controller.dart';

/// What was paid back on [loan], newest first.
Future<void> showLoanHistoryDialog(BuildContext context, Loan loan) =>
    showDialog<void>(context: context, builder: (_) => _LoanHistoryDialog(loan: loan));

class _LoanHistoryDialog extends ConsumerWidget {
  const _LoanHistoryDialog({required this.loan});

  final Loan loan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repayments = ref.watch(loanRepaymentsProvider(loan.id));
    return TestId(
      'loan-history-dialog',
      child: AlertDialog(
        title: const Text('상환 내역'),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              TestId(
                'loan-history-summary',
                child: Text(
                  '${loan.bankName} ${loan.accountNumber} · 원금 ${formatUsd(loan.amount)} · 이자 ${formatUsd(loan.interest)}',
                ),
              ),
              const SizedBox(height: 12),
              repayments.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => LoadFailed(
                  id: 'loan-history-error',
                  message: '상환 내역을 불러오지 못했습니다.',
                  onRetry: () => ref.invalidate(loanRepaymentsProvider(loan.id)),
                ),
                data: (list) => list.isEmpty
                    ? const TestId('loan-history-empty', child: Text('상환한 내역이 없습니다'))
                    : TestId(
                        'loan-history-list',
                        child: Column(children: [for (final r in list) _RepaymentTile(repayment: r)]),
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TestId(
            'loan-history-close',
            child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('닫기')),
          ),
        ],
      ),
    );
  }
}

class _RepaymentTile extends StatelessWidget {
  const _RepaymentTile({required this.repayment});

  final LoanRepayment repayment;

  @override
  Widget build(BuildContext context) {
    final r = repayment;
    final paid = r.createdAt;
    return TestId(
      'loan-history-item-${r.id}',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('${formatUsd(r.amount)} (원금 ${formatUsd(r.principal)}, 이자 ${formatUsd(r.interest)})'),
        subtitle: Text(
          [
            if (paid != null) DateFormat('yyyy/MM/dd HH:mm').format(paid.toLocal()),
            '남은 상환액 ${formatUsd(r.remainingAfter)}',
          ].join(' · '),
        ),
      ),
    );
  }
}
