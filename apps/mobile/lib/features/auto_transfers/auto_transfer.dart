/// Money that moves by itself on a day of every month.
class AutoTransfer {
  const AutoTransfer({
    required this.id,
    required this.kind,
    required this.amount,
    required this.dayOfMonth,
    required this.memo,
    required this.status,
    required this.nextRunOn,
    required this.targetName,
  });

  factory AutoTransfer.fromJson(Map<String, dynamic> json) => AutoTransfer(
        id: json['id'] as String,
        kind: json['kind'] as String,
        amount: json['amount'] as int,
        dayOfMonth: json['dayOfMonth'] as int,
        memo: json['memo'] as String? ?? '',
        status: json['status'] as String,
        nextRunOn: json['nextRunOn'] as String?,
        targetName: json['targetName'] as String? ?? '',
      );

  final String id;

  /// `transfer` (to another member) or `loan` (repays a loan).
  final String kind;

  /// In cents.
  final int amount;
  final int dayOfMonth;
  final String memo;

  /// `active`, `canceled` or `finished` (the loan is repaid).
  final String status;

  /// YYYY-MM-DD, only while active.
  final String? nextRunOn;

  /// Who or what gets the money: a name and an account, or the loan account.
  final String targetName;

  bool get isActive => status == 'active';

  String get kindText => autoTransferKindText(kind);

  String get statusText => switch (status) {
        'active' => '다음 실행일 $nextRunOn',
        'finished' => '상환 완료',
        _ => '해지됨',
      };
}

String autoTransferKindText(String kind) => kind == 'loan' ? '대출 상환' : '회원에게 이체';

/// What an automatic transfer did on one day.
class AutoTransferRun {
  const AutoTransferRun({
    required this.id,
    required this.dueOn,
    required this.amount,
    required this.completed,
    required this.reason,
  });

  factory AutoTransferRun.fromJson(Map<String, dynamic> json) => AutoTransferRun(
        id: json['id'] as String,
        dueOn: json['dueOn'] as String,
        amount: json['amount'] as int,
        completed: json['status'] == 'completed',
        reason: json['reason'] as String?,
      );

  final String id;

  /// YYYY-MM-DD, the day it was meant for.
  final String dueOn;

  /// In cents. A failed run moved nothing.
  final int amount;
  final bool completed;

  /// Why it failed, in the words of the server.
  final String? reason;
}

/// The day it is in Korea (UTC+9, no summer time), as YYYY-MM-DD. The server counts in
/// Korean days, wherever the phone is.
String todayInKorea([DateTime? now]) =>
    _day((now ?? DateTime.now()).toUtc().add(const Duration(hours: 9)));

/// The first run day after [after] (never that day itself), the same as the server.
/// A month without that day uses its last day.
String nextRunOn(int dayOfMonth, String after) {
  final from = DateTime.parse('${after}T00:00:00Z');
  String inMonth(int later) {
    final lastDay = DateTime.utc(from.year, from.month + later + 1, 0).day;
    return _day(DateTime.utc(from.year, from.month + later, dayOfMonth < lastDay ? dayOfMonth : lastDay));
  }

  return inMonth(0).compareTo(after) > 0 ? inMonth(0) : inMonth(1);
}

String _day(DateTime date) => date.toIso8601String().substring(0, 10);
