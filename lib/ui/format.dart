/// French formatting helpers (manual — no intl dependency needed here).

/// 1390 -> "13,90 €" ; 123456 -> "1 234,56 €" ; negative handled.
String formatCents(int cents) {
  final sign = cents < 0 ? '-' : '';
  final abs = cents.abs();
  final euros = abs ~/ 100;
  final rest = (abs % 100).toString().padLeft(2, '0');
  final digits = euros.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return '$sign$buffer,$rest €';
}

/// HH:mm, zero-padded.
String formatTime(DateTime time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// "Yanis K." -> "YK", "Emma" -> "E", ""/null -> "?".
String initialsOf(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0].toUpperCase();
  if (parts.length == 1) return first;
  return '$first${parts.last[0].toUpperCase()}';
}
