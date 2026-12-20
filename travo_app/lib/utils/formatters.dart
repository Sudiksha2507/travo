String formatTimeMinutes(int minutes) {
  final normalized = ((minutes % 1440) + 1440) % 1440;
  final h24 = normalized ~/ 60;
  final min = normalized % 60;
  final suffix = h24 >= 12 ? 'PM' : 'AM';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:${min.toString().padLeft(2, '0')} $suffix';
}
