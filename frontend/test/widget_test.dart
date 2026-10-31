import 'package:flutter_test/flutter_test.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/app_colors.dart';

void main() {
  test('BuyTogether uses the Material 3 forest green brand theme', () {
    expect(AppTheme.appTHeme.useMaterial3, isTrue);
    expect(AppTheme.appTHeme.colorScheme.primary, AppColors.primaryGreenColor);
  });
}
