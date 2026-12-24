import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/test_id.dart';
import '../transaction_widgets.dart';
import 'create_transaction_controller.dart';
import 'user_summary.dart';

/// Searches the other members and lets the user choose one. Members without a bank
/// account are not shown: nothing can be sent to them.
class UserPicker extends ConsumerStatefulWidget {
  const UserPicker({required this.onSelected, super.key});

  final ValueChanged<UserSummary> onSelected;

  @override
  ConsumerState<UserPicker> createState() => _UserPickerState();
}

class _UserPickerState extends ConsumerState<UserPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Search 200 ms after the user stops typing (same as the web).
  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider(_query));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TestId(
            'user-list-search-input',
            child: TextField(
              controller: _search,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: '이름 또는 전화번호로 검색...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ),
        Expanded(
          child: users.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: TestId(
                'user-list-error',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('사용자를 불러오지 못했습니다.'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(usersProvider(_query)),
                      child: const Text('다시 시도'),
                    ),
                  ],
                ),
              ),
            ),
            data: (all) {
              final list = all.where((user) => user.hasBankAccount).toList();
              if (list.isEmpty) {
                return const Center(
                  child: TestId('user-list-empty', child: Text('검색 결과가 없습니다.')),
                );
              }
              return TestId(
                'users-list',
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) => _UserTile(user: list[i], onTap: () => widget.onSelected(list[i])),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap});

  final UserSummary user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TestId(
      'user-list-item-${user.id}',
      child: ListTile(
        leading: InitialAvatar(user.fullName),
        title: Text(user.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('@${user.username}'),
        onTap: onTap,
      ),
    );
  }
}
