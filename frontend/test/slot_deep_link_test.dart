import 'package:ecom/core/deep_links/slot_deep_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extracts a slot id from a BuyTogether slot link', () {
    expect(
      slotIdFromDeepLink(
        Uri.parse('buytogether://slots/65f0c84b1d2e3a4b5c6d7e8f'),
      ),
      '65f0c84b1d2e3a4b5c6d7e8f',
    );
  });

  test('rejects other schemes, hosts, and malformed slot ids', () {
    expect(
        slotIdFromDeepLink(Uri.parse('https://example.com/slots/abc')), isNull);
    expect(slotIdFromDeepLink(Uri.parse('buytogether://users/abc')), isNull);
    expect(
        slotIdFromDeepLink(Uri.parse('buytogether://slots/not-an-id')), isNull);
  });
}
