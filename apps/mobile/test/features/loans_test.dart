import 'package:cypress_realworld_for_personal_portfolio_mobile/features/loans/loan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_server.dart';

FakeServer newServer({List<Map<String, dynamic>>? accounts}) => FakeServer(
      signedIn: true,
      accounts: accounts ?? [testAccount('b1', bank: 'First Bank'), testAccount('b2', bank: 'Second Bank')],
    );

Future<void> openLoans(WidgetTester tester) async {
  await tapId(tester, 'sidenav-more');
  await tapId(tester, 'sidenav-loans');
}

Finder textIn(String id, String text) => find.descendant(of: byId(id), matching: find.text(text));

void main() {
  test('the interest is the same as on the server', () {
    int interest(int dollars, int rate, int months) =>
        loanInterestCents(dollars: dollars, annualRateBp: rate, termMonths: months);
    expect(interest(1000, 590, 12), 5900);
    expect(interest(1000, 590, 24), 11800);
    expect(interest(500, 890, 36), 13400); // 133.5: rounded up
    expect(interest(1, 380, 12), 100);
    expect(formatRate(380), '3.8%');
    expect(formatRate(400), '4%');
  });

  testWidgets('takes a loan: shows the interest first, sends the choices, and lists the account', (tester) async {
    final server = newServer();
    await pumpApp(tester, server);
    await openLoans(tester);
    expect(byId('loan-empty'), findsOneWidget);

    await tapId(tester, 'loan-new');
    await tapId(tester, 'loan-product-credit');
    await tapId(tester, 'loan-bank-신환은행');
    await tapId(tester, 'loan-term-24');
    await tapId(tester, 'loan-account-b2');
    await enter(tester, 'loan-amount-input', '1000');
    await tester.pump();
    expect(textIn('loan-amount-help', '이자 \$118 · 갚을 총액 \$1,118'), findsOneWidget);

    await tapId(tester, 'loan-submit');
    expect(server.bodies['POST /loans'], {
      'product': 'credit',
      'bankName': '신환은행',
      'termMonths': 24,
      'bankAccountId': 'b2',
      'amount': 1000,
    });
    expect(byId('loan-done'), findsOneWidget);
    expect(find.text('신용대출 \$1,000'), findsOneWidget);
    expect(find.text('남은 상환액 \$1,000'), findsOneWidget);
  });

  testWidgets('an amount outside the product is not sent', (tester) async {
    final server = newServer();
    await pumpApp(tester, server);
    await openLoans(tester);
    await tapId(tester, 'loan-new');
    await tapId(tester, 'loan-product-credit');
    for (final (text, notice) in [
      ('0', '금액은 1달러 이상이어야 합니다.'),
      ('50001', '금액은 \$50,000 이하여야 합니다.'),
    ]) {
      await enter(tester, 'loan-amount-input', text);
      await tapId(tester, 'loan-submit');
      expect(find.text(notice), findsOneWidget);
      expect(byId('loan-amount-help'), findsNothing);
    }
    expect(server.calls, isNot(contains('POST /loans')));
  });

  testWidgets('without a bank account it offers to make one', (tester) async {
    await pumpApp(tester, newServer(accounts: []));
    await openLoans(tester);
    await tapId(tester, 'loan-new');
    expect(byId('loan-no-account'), findsOneWidget);
    expect(byId('loan-submit'), findsNothing);
    await tapId(tester, 'loan-go-bankaccounts');
    expect(find.text('은행 계좌 만들기'), findsWidgets);
  });

  testWidgets('no answer to a loan: it is not offered again, and the next one asks first', (tester) async {
    final server = newServer()..loseAnswer.add('POST /loans');
    await pumpApp(tester, server);
    await openLoans(tester);
    await tapId(tester, 'loan-new');
    await enter(tester, 'loan-amount-input', '10');
    await tapId(tester, 'loan-submit');
    expect(byId('loan-submit'), findsNothing);
    expect(byId('loan-error'), findsOneWidget);

    await tapId(tester, 'loan-check-history');
    expect(byId('loan-list'), findsOneWidget); // the server did it
    await tapId(tester, 'loan-new');
    await enter(tester, 'loan-amount-input', '10');
    await tapId(tester, 'loan-submit');
    expect(byId('unconfirmed-dialog'), findsOneWidget);
    expect(server.calls.where((c) => c == 'POST /loans'), hasLength(1));
  });

  testWidgets('repays in parts; a refusal stays in the dialog; repaid has no button', (tester) async {
    final server = newServer()..loans.add(testLoan('l1', remaining: 105900));
    await pumpApp(tester, server);
    await openLoans(tester);
    expect(textIn('loan-remaining-l1', '남은 상환액 \$1,059'), findsOneWidget);

    await tapId(tester, 'loan-repay-l1');
    await tapId(tester, 'loan-repay-account-b2');
    await enter(tester, 'loan-repay-amount-input', '1060');
    await tapId(tester, 'loan-repay-submit');
    expect(find.text('금액은 남은 상환액(\$1,059) 이하여야 합니다.'), findsOneWidget);

    server.loanRefusal = 'not enough balance';
    await enter(tester, 'loan-repay-amount-input', '59');
    await tapId(tester, 'loan-repay-submit');
    expect(textIn('loan-repay-error', '선택한 계좌의 잔액이 부족합니다'), findsOneWidget);

    server.loanRefusal = null;
    await tapId(tester, 'loan-repay-submit');
    expect(byId('loan-repay-dialog'), findsNothing);
    expect(server.bodies['POST /loans/l1/repayments'], {'bankAccountId': 'b2', 'amount': 59});
    expect(textIn('loan-remaining-l1', '남은 상환액 \$1,000'), findsOneWidget);

    await tapId(tester, 'loan-repay-l1');
    await enter(tester, 'loan-repay-amount-input', '1000');
    await tapId(tester, 'loan-repay-submit');
    expect(textIn('loan-remaining-l1', '상환 완료'), findsOneWidget);
    expect(byId('loan-repay-l1'), findsNothing);
  });

  testWidgets('the history shows principal and interest, or says that it is empty', (tester) async {
    final server = newServer()
      ..loans.addAll([testLoan('l1', remaining: 98900), testLoan('l2', remaining: 105900)])
      ..repayments['l1'] = [
        {'id': 'r1', 'amount': 4000, 'principal': 1100, 'interest': 2900, 'remainingAfter': 98900, 'createdAt': '2026-12-24T03:00:00.000Z'},
      ];
    await pumpApp(tester, server);
    await openLoans(tester);
    await tapId(tester, 'loan-history-l1');
    expect(textIn('loan-history-item-r1', '\$40 (원금 \$11, 이자 \$29)'), findsOneWidget);
    await tapId(tester, 'loan-history-close');
    await tapId(tester, 'loan-history-l2');
    expect(byId('loan-history-empty'), findsOneWidget);
  });

  testWidgets('a list that cannot be read is not shown as "no loans"', (tester) async {
    final server = newServer()..htmlError.add('GET /loans');
    await pumpApp(tester, server);
    await openLoans(tester);
    expect(byId('loan-empty'), findsNothing);
    server.htmlError.clear();
    await tester.tap(find.widgetWithText(OutlinedButton, '다시 시도'));
    await tester.pumpAndSettle();
    expect(byId('loan-empty'), findsOneWidget);
  });
}
