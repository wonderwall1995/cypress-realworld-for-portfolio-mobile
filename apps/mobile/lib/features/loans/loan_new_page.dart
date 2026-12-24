import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/choice_chips.dart';
import '../../core/error_text.dart';
import '../../core/form_check.dart';
import '../../core/load_failed.dart';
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
import 'loans_controller.dart';

/// "대출 받기": the product, the bank, the term, the account that gets the money, and the
/// amount. The money is there at once. While the request is on its way the screen cannot
/// be left, and without an answer it is not offered again (like the deposit).
class LoanNewPage extends ConsumerStatefulWidget {
  const LoanNewPage({super.key});

  @override
  ConsumerState<LoanNewPage> createState() => _LoanNewPageState();
}

class _LoanNewPageState extends ConsumerState<LoanNewPage> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  String? _productId;
  String? _bankName;
  int _termMonths = loanTermsMonths.first;
  String? _accountId;
  bool _busy = false;
  bool _unknown = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  // What is not chosen yet is the first of the list.
  LoanProduct _product(LoanOptions options) =>
      options.products.firstWhere((p) => p.id == _productId, orElse: () => options.products.first);

  String _account(List<BankAccount> accounts) =>
      accounts.any((a) => a.id == _accountId) ? _accountId! : accounts.first.id;

  String? _validate(String? text, LoanProduct product) {
    final wrong = validateDollars(text);
    if (wrong != null) return wrong;
    final max = product.maxDollars;
    return int.parse(text!.trim()) > max ? '금액은 ${formatUsd(max * 100)} 이하여야 합니다.' : null;
  }

  Future<void> _submit(LoanOptions options, List<BankAccount> accounts) async {
    // A second tap in the same frame must not send a second request.
    if (_busy || _unknown || !checkForm(_formKey)) return;
    final product = _product(options);
    final dollars = int.parse(_amount.text.trim());
    switch (await askBeforeSending(context, ref, MoneyKind.loan)) {
      case BeforeSending.send:
        break;
      case BeforeSending.history:
        if (mounted) _leaveAndRead();
        return;
      case BeforeSending.cancel:
        return;
    }
    if (!mounted || _busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final money = ref.read(moneyStatusProvider.notifier);
    final unconfirmed = ref.read(unconfirmedMoneyProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).takeLoan(
            product: product.id,
            bankName: _bankName ?? options.banks.first,
            termMonths: _termMonths,
            bankAccountId: _account(accounts),
            amount: dollars,
          );
      unawaited(money.refresh(afterWrite: true));
      messenger.showSnackBar(
        SnackBar(
          content: TestId('loan-done', child: Text('${product.name} ${formatUsd(dollars * 100)}가 입금되었습니다')),
        ),
      );
      if (mounted) _leave();
    } on ApiException catch (e) {
      if (e.resultUnknown) {
        unconfirmed.add(MoneyKind.loan, '${product.name} ${formatUsd(dollars * 100)}');
      }
      if (!mounted) return;
      setState(() {
        _error = serverRefusalText(e, base: '대출을 받지 못했습니다');
        _unknown = e.resultUnknown;
      });
      // The refusal may mean that the accounts on the screen are old.
      if (!e.isConnection) unawaited(ref.read(bankAccountsProvider.notifier).reload());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leave() {
    setState(() => _busy = false);
    context.pop();
  }

  void _leaveAndRead() {
    unawaited(ref.read(moneyStatusProvider.notifier).refresh());
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(loanOptionsProvider);
    final accounts = ref.watch(bankAccountsProvider);

    final Widget body;
    if (options.value case final LoanOptions o?) {
      body = switch (accounts.value) {
        null when accounts.hasError => _failed(),
        null => const Center(child: CircularProgressIndicator()),
        [] => const _NoAccount(),
        final list => _form(o, list),
      };
    } else {
      body = options.hasError ? _failed() : const Center(child: CircularProgressIndicator());
    }

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('대출 받기')),
        body: SafeArea(top: false, child: body),
      ),
    );
  }

  Widget _failed() => LoadFailed(
        id: 'loan-options-error',
        message: '대출 정보를 불러오지 못했습니다.',
        onRetry: () {
          ref.invalidate(loanOptionsProvider);
          ref.read(bankAccountsProvider.notifier).reload();
        },
      );

  Widget _form(LoanOptions options, List<BankAccount> accounts) {
    final product = _product(options);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: TestId(
        'loan-form',
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                FormErrorBanner(id: 'loan-error', message: _error!),
                const SizedBox(height: 16),
              ],
              TestId(
                'loan-product',
                child: RadioGroup<String>(
                  groupValue: product.id,
                  onChanged: (id) => setState(() => _productId = id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('대출 상품', style: Theme.of(context).textTheme.titleSmall),
                      for (final p in options.products)
                        TestId(
                          'loan-product-${p.id}',
                          child: RadioListTile<String>(
                            value: p.id,
                            contentPadding: EdgeInsets.zero,
                            title: Text(p.name),
                            subtitle: Text(
                              '연 ${formatRate(p.annualRateBp)} · 한 번에 최대 ${formatUsd(p.maxDollars * 100)}',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ChoiceChips<String>(
                id: 'loan-bank',
                title: '대출 은행',
                values: options.banks,
                selected: _bankName ?? options.banks.first,
                labelOf: (name) => name,
                onChanged: (name) => setState(() => _bankName = name),
              ),
              const SizedBox(height: 16),
              ChoiceChips<int>(
                id: 'loan-term',
                title: '대출 기간',
                values: loanTermsMonths,
                selected: _termMonths,
                labelOf: (months) => '$months개월',
                onChanged: (months) => setState(() => _termMonths = months),
              ),
              const SizedBox(height: 16),
              MyAccountPicker(
                idPrefix: 'loan-account',
                title: '입금받을 은행 계좌',
                accounts: accounts,
                selectedId: _account(accounts),
                onChanged: (id) => setState(() => _accountId = id),
              ),
              const SizedBox(height: 16),
              TestId(
                'loan-amount-input',
                child: TextFormField(
                  controller: _amount,
                  decoration: const InputDecoration(
                    labelText: '대출 금액',
                    prefixText: '\$ ',
                    helperText: '달러 단위로 입력합니다.',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(options, accounts),
                  validator: (text) => _validate(text, product),
                ),
              ),
              const SizedBox(height: 8),
              // What it costs, before anything is sent.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _amount,
                builder: (_, value, __) {
                  if (_validate(value.text, product) != null) return const SizedBox.shrink();
                  final dollars = int.parse(value.text.trim());
                  final interest = loanInterestCents(
                    dollars: dollars,
                    annualRateBp: product.annualRateBp,
                    termMonths: _termMonths,
                  );
                  return TestId(
                    'loan-amount-help',
                    child: Text(
                      '이자 ${formatUsd(interest)} · 갚을 총액 ${formatUsd(dollars * 100 + interest)}',
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              if (_unknown)
                TestId(
                  'loan-check-history',
                  child: FilledButton(onPressed: _leaveAndRead, child: const Text('내역 확인')),
                )
              else
                TestId(
                  'loan-submit',
                  child: BusyFilledButton(
                    label: '대출 받기',
                    busy: _busy,
                    onPressed: () => _submit(options, accounts),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoAccount extends StatelessWidget {
  const _NoAccount();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TestId('loan-no-account', child: Text('대출을 받으려면 은행 계좌가 필요합니다.')),
          const SizedBox(height: 16),
          TestId(
            'loan-go-bankaccounts',
            child: FilledButton(
              onPressed: () => context.push('/bankaccounts/new'),
              child: const Text('은행 계좌 만들기'),
            ),
          ),
        ],
      ),
    );
  }
}
