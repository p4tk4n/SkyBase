String fmtNum(num n) {
  if (n == n.roundToDouble()) {
    final s = n.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
  return n.toStringAsFixed(1);
}

/// "= 3 stacks + 12" helper for Minecraft quantities.
String? stackHint(num n) {
  if (n < 64 || n != n.roundToDouble()) return null;
  final i = n.round();
  final stacks = i ~/ 64;
  final rest = i % 64;
  final s = '$stacks stack${stacks == 1 ? '' : 's'}';
  return rest == 0 ? s : '$s + $rest';
}

String fmtDuration(num seconds) {
  var s = seconds.round();
  if (s < 60) return '${s}s';
  final d = s ~/ 86400;
  s %= 86400;
  final h = s ~/ 3600;
  s %= 3600;
  final m = s ~/ 60;
  final parts = <String>[];
  if (d > 0) parts.add('${d}d');
  if (h > 0) parts.add('${h}h');
  if (m > 0 && d == 0) parts.add('${m}m');
  return parts.join(' ');
}
