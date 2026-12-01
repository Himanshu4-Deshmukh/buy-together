import 'package:ecom/core/utils/price_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats INR prices using lakh and crore units', () {
    expect(formatPriceInr(4500000), '₹45 L');
    expect(formatPriceInr(1800000), '₹18 L');
    expect(formatPriceInr(12000000), '₹1.2 Cr');
    expect(formatPriceInr(9500000), '₹95 L');
    expect(formatPriceInr(85000), '₹85,000');
  });
}
