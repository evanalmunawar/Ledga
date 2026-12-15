import 'dart:math';

/// Hitungan progres satu target tabungan.
class GoalProgress {
  final double target;
  final double saved;

  const GoalProgress({required this.target, required this.saved});

  double get remaining => max(0, target - saved);

  /// 0.0 - 1.0, untuk progress bar.
  double get ratio =>
      target <= 0 ? 1 : (saved / target).clamp(0.0, 1.0).toDouble();

  bool get reached => saved >= target;
}

/// Perkiraan setoran per bulan agar [remaining] tercapai sebelum [deadline].
///
/// Null jika tidak ada tenggat, target sudah tercapai, atau tenggat sudah
/// lewat. Sisa waktu dibulatkan ke atas dan minimal 1 bulan.
double? monthlyNeeded({
  required double remaining,
  required DateTime? deadline,
  required DateTime now,
}) {
  if (deadline == null || remaining <= 0) return null;
  final today = DateTime(now.year, now.month, now.day);
  final end = DateTime(deadline.year, deadline.month, deadline.day);
  final days = end.difference(today).inDays;
  if (days < 0) return null;
  final months = max(1, (days / 30.4375).ceil());
  return (remaining / months).ceilToDouble();
}
