import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/session.dart';
import 'auto_transfer.dart';

/// What an automatic transfer did, the newest day first.
final autoTransferRunsProvider =
    FutureProvider.autoDispose.family<List<AutoTransferRun>, String>((ref, id) async {
  final raw = await ref.watch(apiClientProvider).getAutoTransferRuns(id);
  return readAnswer(() => raw.map(AutoTransferRun.fromJson).toList());
});

/// The signed-in user's automatic transfers, newest first (the order of the server).
class AutoTransfersController extends AsyncNotifier<List<AutoTransfer>> {
  @override
  Future<List<AutoTransfer>> build() async {
    final userId = ref.watch(sessionProvider.select((s) => s.user?['id']));
    if (userId == null) return const [];
    return _fetch();
  }

  Future<List<AutoTransfer>> _fetch() async {
    final raw = await ref.read(apiClientProvider).getAutoTransfers();
    return readAnswer(() => raw.map(AutoTransfer.fromJson).toList());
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

  /// Stops one. Throws [ApiException] when the server refuses. The list is read again
  /// either way: a refusal may mean that it is old.
  Future<void> cancel(String id) async {
    try {
      await ref.read(apiClientProvider).cancelAutoTransfer(id);
    } finally {
      if (ref.mounted) await refresh();
    }
  }
}

final autoTransfersProvider =
    AsyncNotifierProvider.autoDispose<AutoTransfersController, List<AutoTransfer>>(
  AutoTransfersController.new,
);
