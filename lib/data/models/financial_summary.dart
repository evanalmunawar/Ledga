/// Ringkasan kondisi keuangan untuk ditampilkan di layar beranda.
class FinancialSummary {
  final double totalBalance;
  final double totalIncomeThisMonth;
  final double totalExpenseThisMonth;

  const FinancialSummary({
    required this.totalBalance,
    required this.totalIncomeThisMonth,
    required this.totalExpenseThisMonth,
  });

  const FinancialSummary.empty()
      : totalBalance = 0,
        totalIncomeThisMonth = 0,
        totalExpenseThisMonth = 0;
}
