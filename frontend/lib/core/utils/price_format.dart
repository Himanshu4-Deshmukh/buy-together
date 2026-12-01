import 'package:intl/intl.dart';

final NumberFormat _indianNumberFormat = NumberFormat.decimalPattern('en_IN');

String formatPriceInr(int amount) {
  if (amount < 100000) return '₹${_indianNumberFormat.format(amount)}';
  if (amount >= 10000000) {
    return '₹${_trimZeros(amount / 10000000)} Cr';
  }
  return '₹${_trimZeros(amount / 100000)} L';
}

String _trimZeros(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.contains('.')
      ? fixed.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
      : fixed;
}
