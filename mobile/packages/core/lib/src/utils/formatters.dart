String formatRupiah(int? amount) {
  if (amount == null) return '-';
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return '${isNegative ? '-' : ''}Rp $buffer';
}

String formatDistance(int? meters) {
  if (meters == null) return '-';
  if (meters < 1000) return '$meters m';
  final km = (meters / 1000).toStringAsFixed(1).replaceAll('.', ',');
  return '$km km';
}

String formatWitaDateTime(DateTime? dateTime) {
  if (dateTime == null) return '-';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final wita = dateTime.toUtc().add(const Duration(hours: 8));
  final hour = wita.hour.toString().padLeft(2, '0');
  final minute = wita.minute.toString().padLeft(2, '0');
  return '${wita.day} ${months[wita.month - 1]} ${wita.year}, $hour:$minute WITA';
}