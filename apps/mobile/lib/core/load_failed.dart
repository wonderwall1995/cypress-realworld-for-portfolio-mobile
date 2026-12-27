import 'package:flutter/material.dart';

import 'test_id.dart';

/// Something could not be read: says so and offers to try again.
class LoadFailed extends StatelessWidget {
  const LoadFailed({required this.id, required this.message, required this.onRetry, super.key});

  final String id;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TestId(
        id,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}
