/// What a member can borrow. The server keeps these in its database.
class LoanProduct {
  const LoanProduct({
    required this.id,
    required this.name,
    required this.maxDollars,
    required this.annualRateBp,
  });

  factory LoanProduct.fromJson(Map<String, dynamic> json) => LoanProduct(
        id: json['id'] as String,
        name: json['name'] as String,
        maxDollars: json['maxDollars'] as int,
        annualRateBp: json['annualRateBp'] as int,
      );

  final String id;
  final String name;

  /// The most one loan can be.
  final int maxDollars;

  /// The yearly rate, 1/100 of a percent (380 = 3.8%).
  final int annualRateBp;
}

/// The products and banks to choose from.
class LoanOptions {
  const LoanOptions({required this.products, required this.banks});

  factory LoanOptions.fromJson(Map<String, dynamic> json) => LoanOptions(
        products: [
          for (final p in json['products'] as List<dynamic>) LoanProduct.fromJson(p as Map<String, dynamic>),
        ],
        banks: [for (final b in json['banks'] as List<dynamic>) (b as Map<String, dynamic>)['name'] as String],
      );

  final List<LoanProduct> products;
  final List<String> banks;

  /// The product's name, or its id when it is not in the list.
  String nameOf(String productId) =>
      products.where((p) => p.id == productId).firstOrNull?.name ?? productId;
}

/// A loan account: it holds the debt, not money. Amounts are in cents.
class Loan {
  const Loan({
    required this.id,
    required this.product,
    required this.bankName,
    required this.accountNumber,
    required this.amount,
    required this.termMonths,
    required this.annualRateBp,
    required this.interest,
    required this.remaining,
    required this.createdAt,
  });

  factory Loan.fromJson(Map<String, dynamic> json) => Loan(
        id: json['id'] as String,
        product: json['product'] as String,
        bankName: json['bankName'] as String,
        accountNumber: json['accountNumber'] as String,
        amount: json['amount'] as int,
        termMonths: json['termMonths'] as int,
        annualRateBp: json['annualRateBp'] as int,
        interest: json['interest'] as int,
        remaining: json['remaining'] as int,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );

  final String id;
  final String product;
  final String bankName;
  final String accountNumber;
  final int amount;
  final int termMonths;
  final int annualRateBp;

  /// The interest of the whole term, fixed when the loan was taken.
  final int interest;

  /// Still owed, principal and interest.
  final int remaining;
  final DateTime? createdAt;

  bool get isRepaid => remaining == 0;
}

/// One repayment. The interest is paid first, then the principal. In cents.
class LoanRepayment {
  const LoanRepayment({
    required this.id,
    required this.amount,
    required this.principal,
    required this.interest,
    required this.remainingAfter,
    required this.createdAt,
  });

  factory LoanRepayment.fromJson(Map<String, dynamic> json) => LoanRepayment(
        id: json['id'] as String,
        amount: json['amount'] as int,
        principal: json['principal'] as int,
        interest: json['interest'] as int,
        remainingAfter: json['remainingAfter'] as int,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );

  final String id;
  final int amount;
  final int principal;
  final int interest;
  final int remainingAfter;
  final DateTime? createdAt;
}

/// How long a loan can run (the server's rule).
const loanTermsMonths = [12, 24, 36];

/// The interest of the whole term in cents, the same as the server: principal x
/// yearly rate x years, rounded up to whole dollars.
int loanInterestCents({required int dollars, required int annualRateBp, required int termMonths}) {
  const yearInBp = 10000 * 12;
  return (dollars * annualRateBp * termMonths + yearInBp - 1) ~/ yearInBp * 100;
}

/// 380 -> `3.8%`.
String formatRate(int annualRateBp) {
  final text = (annualRateBp / 100).toString();
  return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}%';
}
