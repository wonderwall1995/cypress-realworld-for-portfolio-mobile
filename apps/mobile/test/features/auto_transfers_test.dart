import 'package:cypress_realworld_for_personal_portfolio_mobile/features/auto_transfers/auto_transfer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/fake_server.dart';

const _bob = {'id': 'u2', 'firstName': 'Bob', 'lastName': 'Park', 'username': 'bob'};

FakeServer newServer() => FakeServer(signedIn: true, accounts: [testAccount('b1', bank: 'First Bank')])
  ..users.add({..._bob});

Future<void> openAutoTransfers(WidgetTester tester) async {
  await tapId(tester, 'sidenav-more');
  await tapId(tester, 'sidenav-auto-transfers');
}

Finder textIn(String id, String text) => find.descendant(of: byId(id), matching: find.text(text));

Future<void> confirm(WidgetTester tester, String password) async {
  await tester.enterText(
    find.descendant(of: byId('auto-transfer-confirm-password'), matching: find.byType(TextField)),
    password,
  );
  await tester.pump();
  await tapId(tester, 'auto-transfer-confirm-confirm');
}

void main() {
  test('the next day is the same as on the server', () {
    for (final (day, after, expected) in [
      (25, '2026-12-24', '2026-12-25'),
      (24, '2026-12-24', '2027-01-24'), // never the day itself
      (1, '2026-12-31', '2027-01-01'),
      (31, '2027-01-31', '2027-02-28'),
      (31, '2027-02-28', '2027-03-31'),
      (30, '2028-01-30', '2028-02-29'),
    ]) {
      expect(nextRunOn(day, after), expected, reason: '$day after $after');
    }
    expect(todayInKorea(DateTime.utc(2026, 12, 24, 14, 59)), '2026-12-24');
    expect(todayInKorea(DateTime.utc(2026, 12, 24, 15)), '2026-12-25');
  });

  testWidgets('registers one to a member, after a wrong password was refused', (tester) async {
    final server = newServer();
    await pumpApp(tester, server);
    await openAutoTransfers(tester);
    expect(byId('auto-transfer-empty'), findsOneWidget);

    await tapId(tester, 'auto-transfer-new');
    expect(
      tester.widget<FilledButton>(find.descendant(of: byId('auto-transfer-submit'), matching: find.byType(FilledButton))).onPressed,
      isNull, // nobody is chosen yet
    );
    await tapId(tester, 'auto-transfer-receiver-change');
    await tapId(tester, 'user-list-item-u2');
    expect(textIn('auto-transfer-receiver', '받는 사람: Park Bob'), findsOneWidget);
    await enter(tester, 'auto-transfer-amount-input', '100');
    await tapId(tester, 'auto-transfer-day-31');
    await enter(tester, 'auto-transfer-memo-input', '월세');
    await tapId(tester, 'auto-transfer-submit');

    await confirm(tester, 'wrong');
    expect(textIn('auto-transfer-confirm-error', '비밀번호가 맞지 않습니다'), findsOneWidget);
    expect(server.calls, isNot(contains('POST /autoTransfers')));

    await confirm(tester, server.password);
    expect(server.bodies['POST /autoTransfers'], {
      'kind': 'transfer',
      'fromAccountId': 'b1',
      'amount': 100,
      'dayOfMonth': 31,
      'password': server.password,
      'receiverId': 'u2',
      'toAccountId': 'o-u2',
      'memo': '월세',
    });
    expect(byId('auto-transfer-done'), findsOneWidget);
    expect(find.text('다음 실행일 2027-01-31'), findsOneWidget);
  });

  testWidgets('registers one to a loan; a repaid loan is not offered', (tester) async {
    final server = newServer()
      ..loans.addAll([testLoan('paid', remaining: 0), testLoan('owed', remaining: 105900)]);
    await pumpApp(tester, server);
    await openAutoTransfers(tester);
    await tapId(tester, 'auto-transfer-new');
    await tapId(tester, 'auto-transfer-kind-loan');
    expect(byId('auto-transfer-loan-paid'), findsNothing);
    expect(byId('auto-transfer-loan-owed'), findsOneWidget);
    expect(byId('auto-transfer-memo-input'), findsNothing);
    await enter(tester, 'auto-transfer-amount-input', '500');
    await tapId(tester, 'auto-transfer-submit');
    await confirm(tester, server.password);
    expect(server.bodies['POST /autoTransfers'], {
      'kind': 'loan',
      'fromAccountId': 'b1',
      'amount': 500,
      'dayOfMonth': 1,
      'password': server.password,
      'loanId': 'owed',
    });
  });

  testWidgets('no answer: it is not offered again in the dialog, and the next one asks first', (tester) async {
    final server = newServer()
      ..loans.add(testLoan('owed', remaining: 105900))
      ..loseAnswer.add('POST /autoTransfers');
    await pumpApp(tester, server);
    await openAutoTransfers(tester);
    for (var i = 0; i < 2; i += 1) {
      await tapId(tester, 'auto-transfer-new');
      await tapId(tester, 'auto-transfer-kind-loan');
      await enter(tester, 'auto-transfer-amount-input', '500');
      await tapId(tester, 'auto-transfer-submit');
      if (i == 1) break;
      await confirm(tester, server.password);
      expect(byId('auto-transfer-confirm-confirm'), findsNothing);
      await tapId(tester, 'auto-transfer-confirm-check-history');
      expect(byId('auto-transfer-list'), findsOneWidget); // the server did it
    }
    expect(byId('unconfirmed-dialog'), findsOneWidget);
    expect(server.calls.where((c) => c == 'POST /autoTransfers'), hasLength(1));
  });

  testWidgets('cancel asks first; then the status changes and the button is gone', (tester) async {
    final server = newServer()..autoTransfers.add(testAutoTransfer('a1'));
    await pumpApp(tester, server);
    await openAutoTransfers(tester);
    await tapId(tester, 'auto-transfer-cancel-a1');
    await tapId(tester, 'auto-transfer-cancel-close');
    expect(server.calls, isNot(contains('DELETE /autoTransfers/a1')));

    await tapId(tester, 'auto-transfer-cancel-a1');
    await tapId(tester, 'auto-transfer-cancel-confirm');
    expect(textIn('auto-transfer-status-a1', '해지됨'), findsOneWidget);
    expect(byId('auto-transfer-cancel-a1'), findsNothing);
  });

  testWidgets('the runs show what moved, and why one failed', (tester) async {
    final server = newServer()
      ..autoTransfers.add(testAutoTransfer('a1'))
      ..autoTransferRuns['a1'] = [
        {'id': 'r2', 'dueOn': '2027-02-28', 'amount': 10000, 'status': 'failed', 'reason': 'not enough balance in this bank account'},
        {'id': 'r1', 'dueOn': '2027-01-31', 'amount': 10000, 'status': 'completed', 'reason': null},
      ];
    await pumpApp(tester, server);
    await openAutoTransfers(tester);
    await tapId(tester, 'auto-transfer-runs-a1');
    expect(textIn('auto-transfer-run-r1', '2027-01-31 · \$100 · 완료'), findsOneWidget);
    expect(textIn('auto-transfer-run-r2', '2027-02-28 · \$100 · 실패'), findsOneWidget);
    expect(textIn('auto-transfer-run-r2', '선택한 계좌의 잔액이 부족합니다'), findsOneWidget);
  });
}
