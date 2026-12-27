import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/choice_chips.dart';
import '../../core/form_check.dart';
import '../../core/load_failed.dart';
import '../../core/providers.dart';
import '../../core/test_id.dart';
import '../bank_accounts/account_pickers.dart';
import '../bank_accounts/bank_account.dart';
import '../bank_accounts/bank_accounts_controller.dart';
import '../bank_accounts/other_account.dart';
import '../loans/loan.dart';
import '../loans/loans_controller.dart';
import '../money/unconfirmed.dart';
import '../transactions/amount_input.dart';
import '../transactions/create/create_transaction_controller.dart';
import '../transactions/create/password_confirm_dialog.dart';
import '../transactions/create/user_picker.dart';
import '../transactions/create/user_summary.dart';
import '../transactions/transaction.dart';
import 'auto_transfer.dart';
import 'auto_transfers_controller.dart';

/// Chooses who gets the money. Answers the member, or null when the user goes back.
class AutoTransferReceiverPage extends StatelessWidget {
  const AutoTransferReceiverPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('받는 사람 선택')),
      body: SafeArea(top: false, child: UserPicker(onSelected: (user) => context.pop(user))),
    );
  }
}

/// "자동이체 등록": to a member or to a loan, from which account, how much, and the day of
/// the month. The last step asks for the password once; the runs do not ask.
class AutoTransferNewPage extends ConsumerStatefulWidget {
  const AutoTransferNewPage({super.key});

  @override
  ConsumerState<AutoTransferNewPage> createState() => _AutoTransferNewPageState();
}

class _AutoTransferNewPageState extends ConsumerState<AutoTransferNewPage> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  String _kind = 'transfer';
  UserSummary? _receiver;
  String? _toAccountId;
  String? _loanId;
  String? _fromAccountId;
  int _day = 1;

  @override
  void dispose() {
    _amount.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _chooseReceiver() async {
    final user = await context.push<UserSummary>('/auto-transfers/new/receiver');
    if (user == null || !mounted) return;
    setState(() {
      _receiver = user;
      _toAccountId = null;
    });
  }

  // What is not chosen yet is the first of the list. Null: there is nothing to choose.
  BankAccount? _from(List<BankAccount> list) =>
      list.where((a) => a.id == _fromAccountId).firstOrNull ?? list.firstOrNull;
  OtherAccount? _to(List<OtherAccount> list) =>
      list.where((a) => a.id == _toAccountId).firstOrNull ?? list.firstOrNull;
  Loan? _loan(List<Loan> list) => list.where((l) => l.id == _loanId).firstOrNull ?? list.firstOrNull;

  Future<void> _submit({required BankAccount from, OtherAccount? to, Loan? loan}) async {
    if (!checkForm(_formKey)) return;
    final dollars = int.parse(_amount.text.trim());
    final target = loan == null
        ? '${_receiver!.fullName} · ${to!.bankName} ····${to.last4}'
        : '${loan.bankName} ${loan.accountNumber}';
    switch (await askBeforeSending(context, ref, MoneyKind.autoTransfer)) {
      case BeforeSending.send:
        break;
      case BeforeSending.history:
        if (mounted) _leaveAndRead();
        return;
      case BeforeSending.cancel:
        return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(apiClientProvider);
    final unconfirmed = ref.read(unconfirmedMoneyProvider.notifier);
    final firstDay = nextRunOn(_day, todayInKorea());

    final end = await askPasswordAndSend(
      context,
      idPrefix: 'auto-transfer-confirm',
      question: '자동이체를 등록하겠습니까? 실행할 때는 비밀번호를 묻지 않습니다.',
      from: '${from.bankName} ${from.maskedAccountNumber}',
      to: target,
      amount: '매월 $_day일 ${formatUsd(dollars * 100)}',
      confirmLabel: '등록',
      send: (password) async {
        try {
          await api.createAutoTransfer(
            fromAccountId: from.id,
            amount: dollars,
            dayOfMonth: _day,
            password: password,
            receiverId: loan == null ? _receiver!.id : null,
            toAccountId: to?.id,
            loanId: loan?.id,
            memo: _memo.text.trim(),
          );
        } on ApiException catch (e) {
          if (e.resultUnknown) {
            unconfirmed.add(MoneyKind.autoTransfer, '자동이체 등록: $target, ${formatUsd(dollars * 100)}');
          }
          rethrow;
        }
      },
    );
    if (!mounted) return;
    switch (end) {
      case ConfirmEnd.approved:
        messenger.showSnackBar(
          SnackBar(
            content: TestId(
              'auto-transfer-done',
              child: Text('자동이체를 등록했습니다. 첫 실행일은 $firstDay입니다'),
            ),
          ),
        );
        _leaveAndRead();
      case ConfirmEnd.unknown:
        _leaveAndRead();
      case ConfirmEnd.reselect || null:
        // Refused, or closed: the accounts and loans here may be old.
        unawaited(ref.read(bankAccountsProvider.notifier).reload());
        unawaited(ref.read(loansProvider.notifier).refresh());
        final receiver = _receiver;
        if (receiver != null) ref.invalidate(otherAccountsProvider(receiver.id));
    }
  }

  void _leaveAndRead() {
    if (ref.exists(autoTransfersProvider)) {
      unawaited(ref.read(autoTransfersProvider.notifier).refresh());
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(bankAccountsProvider);
    final loans = ref.watch(loansProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('자동이체 등록')),
      body: SafeArea(
        top: false,
        child: accounts.hasValue && loans.hasValue
            ? _form(accounts.value!, loans.value!.where((l) => !l.isRepaid).toList())
            : accounts.hasError || loans.hasError
                ? LoadFailed(
                    id: 'auto-transfer-form-error',
                    message: '계좌 정보를 불러오지 못했습니다.',
                    onRetry: () {
                      ref.read(bankAccountsProvider.notifier).reload();
                      ref.invalidate(loansProvider);
                    },
                  )
                : const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _form(List<BankAccount> accounts, List<Loan> loans) {
    final toLoan = _kind == 'loan';
    final receiver = _receiver;
    final toAccounts = toLoan || receiver == null ? null : ref.watch(otherAccountsProvider(receiver.id));
    final from = _from(accounts);
    final to = toLoan ? null : _to(toAccounts?.value ?? const []);
    final loan = toLoan ? _loan(loans) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: TestId(
        'auto-transfer-form',
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChoiceChips<String>(
                id: 'auto-transfer-kind',
                title: '종류',
                values: const ['transfer', 'loan'],
                selected: _kind,
                labelOf: autoTransferKindText,
                onChanged: (kind) => setState(() => _kind = kind),
              ),
              const SizedBox(height: 16),
              if (toLoan) _loanPicker(loans, loan) else ..._receiverPicker(receiver, toAccounts, to),
              const SizedBox(height: 16),
              if (accounts.isEmpty) ...[
                const TestId('auto-transfer-no-account', child: Text('출금할 은행 계좌가 없습니다.')),
                TestId(
                  'auto-transfer-go-bankaccounts',
                  child: OutlinedButton(
                    onPressed: () => context.push('/bankaccounts/new'),
                    child: const Text('은행 계좌 만들기'),
                  ),
                ),
              ] else
                MyAccountPicker(
                  idPrefix: 'auto-transfer-from-account',
                  title: '출금할 은행 계좌',
                  accounts: accounts,
                  selectedId: from?.id,
                  onChanged: (id) => setState(() => _fromAccountId = id),
                ),
              const SizedBox(height: 16),
              TestId(
                'auto-transfer-amount-input',
                child: TextFormField(
                  controller: _amount,
                  decoration: const InputDecoration(
                    labelText: '매월 보낼 금액',
                    prefixText: '\$ ',
                    helperText: '달러 단위로 입력합니다.',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: validateDollars,
                ),
              ),
              const SizedBox(height: 16),
              ChoiceChips<int>(
                id: 'auto-transfer-day',
                title: '매월 보낼 날',
                values: [for (var day = 1; day <= 31; day += 1) day],
                selected: _day,
                labelOf: (day) => '$day일',
                onChanged: (day) => setState(() => _day = day),
              ),
              TestId(
                'auto-transfer-day-help',
                child: Text(
                  '첫 실행일: ${nextRunOn(_day, todayInKorea())}${_day > 28 ? ' (그 날이 없는 달은 말일)' : ''}',
                ),
              ),
              if (!toLoan) ...[
                const SizedBox(height: 16),
                TestId(
                  'auto-transfer-memo-input',
                  child: TextFormField(
                    controller: _memo,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: '메모 (선택)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TestId(
                'auto-transfer-submit',
                child: FilledButton(
                  onPressed: from == null || (toLoan ? loan == null : to == null)
                      ? null
                      : () => _submit(from: from, to: to, loan: loan),
                  child: const Text('자동이체 등록'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _receiverPicker(
    UserSummary? receiver,
    AsyncValue<List<OtherAccount>>? accounts,
    OtherAccount? selected,
  ) {
    return [
      if (receiver != null)
        TestId('auto-transfer-receiver', child: Text('받는 사람: ${receiver.fullName}')),
      TestId(
        'auto-transfer-receiver-change',
        child: OutlinedButton(
          onPressed: _chooseReceiver,
          child: Text(receiver == null ? '받는 사람 선택' : '변경'),
        ),
      ),
      if (accounts != null)
        accounts.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => LoadFailed(
            id: 'auto-transfer-to-accounts-error',
            message: '받는 계좌를 불러오지 못했습니다.',
            onRetry: () => ref.invalidate(otherAccountsProvider(receiver!.id)),
          ),
          data: (list) => list.isEmpty
              ? const TestId('auto-transfer-to-no-account', child: Text('상대에게 은행 계좌가 없습니다.'))
              : OtherAccountPicker(
                  idPrefix: 'auto-transfer-to-account',
                  title: '받는 은행 계좌',
                  accounts: list,
                  selectedId: selected?.id,
                  onChanged: (id) => setState(() => _toAccountId = id),
                ),
        ),
    ];
  }

  Widget _loanPicker(List<Loan> loans, Loan? selected) {
    if (loans.isEmpty) {
      return const TestId('auto-transfer-no-loan', child: Text('갚을 대출이 없습니다'));
    }
    return TestId(
      'auto-transfer-loan',
      child: RadioGroup<String>(
        groupValue: selected?.id,
        onChanged: (id) => setState(() => _loanId = id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('갚을 대출 계좌', style: Theme.of(context).textTheme.titleSmall),
            for (final loan in loans)
              TestId(
                'auto-transfer-loan-${loan.id}',
                child: RadioListTile<String>(
                  value: loan.id,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${loan.bankName} ${loan.accountNumber}'),
                  subtitle: Text('남은 상환액 ${formatUsd(loan.remaining)}'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
