import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/session.dart';
import 'loan.dart';

/// The products and banks a loan can be taken from.
final loanOptionsProvider = FutureProvider.autoDispose<LoanOptions>((ref) async {
  final raw = await ref.watch(apiClientProvider).getLoanOptions();
  return readAnswer(() => LoanOptions.fromJson(raw));
});

/// What was paid back on a loan, newest first.
final loanRepaymentsProvider =
    FutureProvider.autoDispose.family<List<LoanRepayment>, String>((ref, loanId) async {
  final raw = await ref.watch(apiClientProvider).getLoanRepayments(loanId);
  return readAnswer(() => raw.map(LoanRepayment.fromJson).toList());
});

/// The signed-in user's loan accounts, newest first (the order of the server).
class LoansController extends AsyncNotifier<List<Loan>> {
  @override
  Future<List<Loan>> build() async {
    final userId = ref.watch(sessionProvider.select((s) => s.user?['id']));
    if (userId == null) return const [];
    return _fetch();
  }

  Future<List<Loan>> _fetch() async {
    final raw = await ref.read(apiClientProvider).getLoans();
    return readAnswer(() => raw.map(Loan.fromJson).toList());
  }

  /// Loads again without the loading state. Returns false when it failed; the old
  /// list stays then.
  Future<bool> refresh() async {
    final api = ref.read(apiClientProvider);
    final session = api.sessionNumber;
    try {
      final list = await _fetch();
      if (!ref.mounted || session != api.sessionNumber) return false;
      state = AsyncData(list);
      return true;
    } on ApiException catch (e, stack) {
      if (!ref.mounted || session != api.sessionNumber) return false;
      if (!state.hasValue) state = AsyncError(e, stack);
      return false;
    }
  }
}

final loansProvider =
    AsyncNotifierProvider.autoDispose<LoansController, List<Loan>>(LoansController.new);
