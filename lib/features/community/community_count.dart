/// Keeps Feed counts short while understating, rather than rounding up, totals.
String formatCommunityCount(int count) {
  if (count < 1000) return '$count';

  const scales = [
    (1000000000000000000, 'E'),
    (1000000000000000, 'Q'),
    (1000000000000, 'T'),
    (1000000000, 'B'),
    (1000000, 'M'),
    (1000, 'K'),
  ];
  final (divisor, suffix) = scales.firstWhere((scale) => count >= scale.$1);
  final whole = count ~/ divisor;
  final tenth = (count % divisor) ~/ (divisor ~/ 10);
  return whole < 10 && tenth != 0 ? '$whole.$tenth$suffix' : '$whole$suffix';
}
