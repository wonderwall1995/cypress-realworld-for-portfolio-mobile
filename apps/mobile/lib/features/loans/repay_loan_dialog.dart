import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/error_text.dart';
import '../../core/form_check.dart';
import '../../core/providers.dart';
import '../../core/test_id.dart';
import '../auth/auth_widgets.dart';
import '../bank_accounts/account_pickers.dart';
import '../bank_accounts/bank_account.dart';
import '../bank_accounts/bank_accounts_controller.dart';
import '../money/money_status.dart';
import '../money/unconfirmed.dart';
import '../transactions/amount_input.dart';
import '../transactions/transaction.dart';
import 'loan.dart';

/// Repays a part or all of [loan] from one of the user's bank accounts.
Future<void> showRepayLoanDialog(BuildContext context, Loan loan) =>
    showDialog<void>(context: context, builder: (_) => _RepayLoanDialog(loan: loan));

/// It closes only when the server approved. While the request is on its way it cannot be
/// closed, and without an answer it is not offered again (like the deposit).
class _RepayLoanDialog extends ConsumerStatefulWidget {
  const _RepayLoanDialog({required this.loan});

  final Loan loan;

  @override
  ConsumerState<_RepayLoanDialog> createState() => _RepayLoanDialogState();
}

class _RepayLoanDialogState extends ConsumerState<_RepayLoanDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _accountId;
  bool _busy = false;
  bool _unknown = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// The chosen account, or the first one. Null when there is none.
  String? _selectedId(List<BankAccount> accounts) =>
      accounts.any((a) => a.id == _accountId) ? _accountId : accounts.firstOrNull?.id;

  String? _validate(String? text) {
    final wrong = validateDollars(text);
    if (wrong != null) return wrong;
    final owed = widget.loan.remaining;
    return int.parse(text!.trim()) * 100 > owed ? '금액은 남은 상환액(${formatUsd(owed)}) 이하여야 합니다.' : null;
  }

  Future<void> _submit() async {
    // A second tap in the same frame must not send a second request.
    if (_busy || _unknown || !checkForm(_formKey)) return;
    final accountId = _selectedId(ref.read(bankAccountsProvider).value ?? const []);
    if (accountId == null) return;
    final dollars = int.parse(_amount.text.trim());
    switch (await askBeforeSending(context, ref, MoneyKind.repayment)) {
      case BeforeSending.send:
        break;
      case BeforeSending.history:
        if (mounted) _closeAndRead();
        return;
      case BeforeSending.cancel:
        return;
    }
    if (!mounted || _busy) return;
    final money = ref.read(moneyStatusProvider.notifier);
    final unconfirmed = ref.read(unconfirmedMoneyProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).repayLoan(widget.loan.id, bankAccountId: accountId, amount: dollars);
      unawaited(money.refresh(afterWrite: true));
      if (mounted) _close();
    } on ApiException catch (e) {
      if (e.resultUnknown) {
        unconfirmed.add(MoneyKind.repayment, '${widget.loan.bankName} 대출 상환 ${formatUsd(dollars * 100)}');
      }
      if (!mounted) return;
      setState(() {
        _error = serverRefusalText(e, base: '상환하지 못했습니다');
        _unknown = e.resultUnknown;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _close() {
    setState(() => _busy = false);
    Navigator.of(context).pop();
  }

  /// The list behind the dialog says what is still owed.
  void _closeAndRead() {
    unawaited(ref.read(moneyStatusProvider.notifier).refresh());
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(bankAccountsProvider).value ?? const <BankAccount>[];
    final loan = widget.loan;
    return TestId(
      'loan-repay-dialog',
      child: PopScope(
        canPop: !_busy,
        child: AlertDialog(
          title: const Text('대출 상환'),
          scrollable: true,
          content: SizedBox(
            width: 400,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${loan.bankName} ${loan.accountNumber}\n남은 상환액 ${formatUsd(loan.remaining)}'),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    FormErrorBanner(id: 'loan-repay-error', message: _error!),
                    const SizedBox(height: 16),
                  ],
                  if (accounts.isEmpty)
                    const TestId('loan-repay-no-account', child: Text('사용할 수 있는 은행 계좌가 없습니다'))
                  else
                    MyAccountPicker(
                      idPrefix: 'loan-repay-account',
                      title: '출금할 은행 계좌',
                      accounts: accounts,
                      selectedId: _selectedId(accounts),
                      onChanged: (id) => setState(() => _accountId = id),
                    ),
                  const SizedBox(height: 16),
                  TestId(
                    'loan-repay-amount-input',
                    child: TextFormField(
                      controller: _amount,
                      decoration: const InputDecoration(
                        labelText: '상환 금액',
                        prefixText: '\$ ',
                        helperText: '달러 단위로 입력합니다.',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      validator: _validate,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TestId(
              'loan-repay-cancel',
              child: TextButton(
                onPressed: _busy ? null : (_unknown ? _closeAndRead : _close),
                child: Text(_unknown ? '닫고 내역 확인' : '취소'),
              ),
            ),
            if (!_unknown)
              TestId(
                'loan-repay-submit',
                child: BusyFilledButton(
                  label: '상환',
                  busy: _busy,
                  onPressed: accounts.isEmpty ? null : _submit,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
