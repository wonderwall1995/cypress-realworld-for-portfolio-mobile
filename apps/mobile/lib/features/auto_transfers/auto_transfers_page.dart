import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/error_text.dart';
import '../../core/header_credit.dart';
import '../../core/load_failed.dart';
import '../../core/test_id.dart';
import '../auth/auth_widgets.dart';
import '../transactions/transaction.dart';
import 'auto_transfer.dart';
import 'auto_transfers_controller.dart';

/// "자동이체": what is registered, its next day, what it did, to stop it, and a button to
/// register a new one.
class AutoTransfersPage extends ConsumerStatefulWidget {
  const AutoTransfersPage({super.key});

  @override
  ConsumerState<AutoTransfersPage> createState() => _AutoTransfersPageState();
}

class _AutoTransfersPageState extends ConsumerState<AutoTransfersPage> {
  String? _error;

  Future<void> _cancel(AutoTransfer auto) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => TestId(
        'auto-transfer-cancel-dialog',
        child: AlertDialog(
          title: const Text('자동이체를 해지하겠습니까?'),
          content: Text('${auto.targetName}\n해지하면 다시 보내지 않습니다. 실행 내역은 남습니다.'),
          actions: [
            TestId(
              'auto-transfer-cancel-close',
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('취소'),
              ),
            ),
            TestId(
              'auto-transfer-cancel-confirm',
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('해지'),
              ),
            ),
          ],
        ),
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _error = null);
    try {
      await ref.read(autoTransfersProvider.notifier).cancel(auto.id);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = serverRefusalText(e, base: '자동이체를 해지하지 못했습니다'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final autoTransfers = ref.watch(autoTransfersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('자동이체'), actions: const [HeaderCredit()]),
      floatingActionButton: TestId(
        'auto-transfer-new',
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/auto-transfers/new'),
          icon: const Icon(Icons.add),
          label: const Text('자동이체 등록'),
        ),
      ),
      body: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FormErrorBanner(id: 'auto-transfer-error', message: _error!),
            ),
          Expanded(
            child: autoTransfers.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => LoadFailed(
                id: 'auto-transfer-list-error',
                message: '자동이체 정보를 불러오지 못했습니다.',
                onRetry: () => ref.invalidate(autoTransfersProvider),
              ),
              data: (list) => list.isEmpty
                  ? const Center(
                      child: TestId('auto-transfer-empty', child: Text('등록한 자동이체가 없습니다')),
                    )
                  : RefreshIndicator(
                      onRefresh: () => ref.read(autoTransfersProvider.notifier).refresh(),
                      child: TestId(
                        'auto-transfer-list',
                        child: ListView.separated(
                          // The last one can be scrolled clear of the round button.
                          padding: const EdgeInsets.only(bottom: 104),
                          itemCount: list.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) =>
                              _AutoTransferTile(auto: list[i], onCancel: () => _cancel(list[i])),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AutoTransferTile extends StatelessWidget {
  const _AutoTransferTile({required this.auto, required this.onCancel});

  final AutoTransfer auto;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TestId(
      'auto-transfer-item-${auto.id}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${auto.kindText} · ${auto.targetName}', style: theme.textTheme.titleSmall),
            Text(
              '매월 ${auto.dayOfMonth}일 · ${formatUsd(auto.amount)} · ${auto.memo}',
              style: theme.textTheme.bodySmall,
            ),
            Row(
              children: [
                Expanded(
                  child: TestId('auto-transfer-status-${auto.id}', child: Text(auto.statusText)),
                ),
                TestId(
                  'auto-transfer-runs-${auto.id}',
                  child: TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _RunsDialog(auto: auto),
                    ),
                    child: const Text('내역'),
                  ),
                ),
                if (auto.isActive)
                  TestId(
                    'auto-transfer-cancel-${auto.id}',
                    child: TextButton(
                      onPressed: onCancel,
                      style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      child: const Text('해지'),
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

/// What an automatic transfer did, the newest day first: the money that moved, or why it
/// did not.
class _RunsDialog extends ConsumerWidget {
  const _RunsDialog({required this.auto});

  final AutoTransfer auto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(autoTransferRunsProvider(auto.id));
    final error = Theme.of(context).colorScheme.error;
    return TestId(
      'auto-transfer-runs-dialog',
      child: AlertDialog(
        title: const Text('자동이체 실행 내역'),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(auto.targetName),
              const SizedBox(height: 12),
              runs.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => LoadFailed(
                  id: 'auto-transfer-runs-error',
                  message: '실행 내역을 불러오지 못했습니다.',
                  onRetry: () => ref.invalidate(autoTransferRunsProvider(auto.id)),
                ),
                data: (list) => list.isEmpty
                    ? const TestId('auto-transfer-runs-empty', child: Text('아직 실행한 내역이 없습니다'))
                    : TestId(
                        'auto-transfer-runs-list',
                        child: Column(
                          children: [
                            for (final run in list)
                              TestId(
                                'auto-transfer-run-${run.id}',
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '${run.dueOn} · ${formatUsd(run.amount)} · ${run.completed ? '완료' : '실패'}',
                                    style: TextStyle(
                                      color: run.completed ? Colors.green.shade800 : error,
                                    ),
                                  ),
                                  subtitle: run.completed
                                      ? null
                                      : Text(knownReasonText(run.reason ?? '') ?? '이체하지 못했습니다'),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TestId(
            'auto-transfer-runs-close',
            child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('닫기')),
          ),
        ],
      ),
    );
  }
}
