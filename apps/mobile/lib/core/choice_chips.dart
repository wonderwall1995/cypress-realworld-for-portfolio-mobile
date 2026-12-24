import 'package:flutter/material.dart';

import 'test_id.dart';

/// One choice out of a few short ones, as a title and chips. The test ids are [id] and
/// `<id>-<value>`, like the options of a drop-down on the web.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    required this.id,
    required this.title,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    super.key,
  });

  final String id;
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;

  /// Null while nothing may be changed.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TestId(
      id,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final value in values)
                TestId(
                  '$id-$value',
                  child: ChoiceChip(
                    label: Text(labelOf(value)),
                    selected: value == selected,
                    onSelected: onChanged == null ? null : (_) => onChanged!(value),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
