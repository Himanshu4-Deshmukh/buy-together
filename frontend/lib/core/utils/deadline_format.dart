import 'package:intl/intl.dart';

const _istOffset = Duration(hours: 5, minutes: 30);

/// Formats the slot's last join date as a date only, independent of device TZ.
String formatBuyingPeriodEndDate({String? lastJoinDate, String? endTimestamp}) {
  DateTime? date;
  if (lastJoinDate != null) {
    date = DateTime.tryParse(lastJoinDate);
  }
  if (date == null && endTimestamp != null) {
    final instant = DateTime.tryParse(endTimestamp);
    if (instant != null) {
      final ist = instant.toUtc().add(_istOffset);
      date = DateTime.utc(ist.year, ist.month, ist.day);
      if (ist.hour == 0 &&
          ist.minute == 0 &&
          ist.second == 0 &&
          ist.millisecond == 0) {
        date = date.subtract(const Duration(days: 1));
      }
    }
  }
  if (date == null) return 'Unavailable';
  final nowIst = DateTime.now().toUtc().add(_istOffset);
  final includeYear = date.year != nowIst.year;
  return DateFormat(includeYear ? 'd MMM yyyy' : 'd MMM', 'en_IN')
      .format(date);
}

String formatIstInstantDate(String? timestamp) {
  final instant = DateTime.tryParse(timestamp ?? '');
  if (instant == null) return 'Unavailable';
  final ist = instant.toUtc().add(_istOffset);
  final date = DateTime.utc(ist.year, ist.month, ist.day);
  final nowIst = DateTime.now().toUtc().add(_istOffset);
  return DateFormat(
          date.year == nowIst.year ? 'd MMM' : 'd MMM yyyy', 'en_IN')
      .format(date);
}

int buyingPeriodLengthDays(
    {required String? createdAt, required String? lastJoinDate}) {
  final start = DateTime.tryParse(createdAt ?? '');
  final end = DateTime.tryParse(lastJoinDate ?? '');
  if (start == null || end == null) return 1;
  final startIst = start.toUtc().add(_istOffset);
  final startDate = DateTime.utc(startIst.year, startIst.month, startIst.day);
  final endDate = DateTime.utc(end.year, end.month, end.day);
  return endDate.difference(startDate).inDays.clamp(1, 30);
}

int buyingPeriodDayNumber({
  required String? createdAt,
  required String? lastJoinDate,
  DateTime? now,
}) {
  final start = DateTime.tryParse(createdAt ?? '');
  final length =
      buyingPeriodLengthDays(createdAt: createdAt, lastJoinDate: lastJoinDate);
  if (start == null) return 1;
  final nowIst = (now ?? DateTime.now()).toUtc().add(_istOffset);
  final startIst = start.toUtc().add(_istOffset);
  final startDate = DateTime.utc(startIst.year, startIst.month, startIst.day);
  final todayIst = DateTime.utc(nowIst.year, nowIst.month, nowIst.day);
  return (todayIst.difference(startDate).inDays + 1).clamp(1, length);
}
