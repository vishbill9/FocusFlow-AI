import 'package:intl/intl.dart';

/// Shared display formatting utilities.
class Formatters {
  Formatters._();

  static String formatTimer(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  static String formatDurationMinutes(int totalSeconds) {
    if (totalSeconds <= 0) return '0m';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0 && minutes > 0) return '${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h';
    if (minutes == 0) return '<1m';
    return '${minutes}m';
  }

  static String formatGreeting(DateTime now) {
    final hour = now.hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 17) return 'Good afternoon!';
    return 'Good evening!';
  }

  static String formatTimestamp(DateTime? dt) {
    if (dt == null) return 'No reading yet';
    return DateFormat('MMM d, HH:mm').format(dt);
  }

  static String formatRelativeTime(DateTime? dt, {DateTime? now}) {
    if (dt == null) return 'Never';
    final ref = now ?? DateTime.now();
    final diff = ref.difference(dt);
    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat('MMM d').format(dt);
  }

  static String formatMetric(double? value, {int decimals = 0, String unit = ''}) {
    if (value == null || value.isNaN || value.isInfinite) return '--';
    final numStr = value.toStringAsFixed(decimals);
    return unit.isEmpty ? numStr : '$numStr $unit';
  }
}
