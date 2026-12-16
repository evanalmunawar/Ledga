/// Lama penguncian sementara setelah salah PIN berturut-turut.
///
/// 1-4 kali salah: tidak dikunci. Ke-5: 30 detik, ke-6: 1 menit,
/// ke-7: 5 menit, ke-8 dan seterusnya: 15 menit. Hitungan direset saat
/// PIN benar.
Duration lockoutDuration(int failedAttempts) {
  if (failedAttempts < 5) return Duration.zero;
  switch (failedAttempts) {
    case 5:
      return const Duration(seconds: 30);
    case 6:
      return const Duration(minutes: 1);
    case 7:
      return const Duration(minutes: 5);
    default:
      return const Duration(minutes: 15);
  }
}

/// PIN yang terlalu mudah ditebak: semua digit sama atau urutan naik/turun.
bool isWeakPin(String pin) {
  if (pin.isEmpty) return true;
  if (pin.split('').every((c) => c == pin[0])) return true;
  const ascending = '01234567890';
  const descending = '09876543210';
  return ascending.contains(pin) || descending.contains(pin);
}
