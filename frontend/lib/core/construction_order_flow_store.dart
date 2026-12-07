import 'package:flutter/foundation.dart';

/// Shared client state for the construction order status and delivery flow.
class ConstructionOrderFlowStore extends ChangeNotifier {
  ConstructionOrderFlowStore._();

  static final ConstructionOrderFlowStore instance =
      ConstructionOrderFlowStore._();

  final Map<String, _OrderFlow> _orders = {};

  void initializeOrder(String id, Map<String, dynamic> initial) {
    final flow = _orders.putIfAbsent(id, () => _OrderFlow());
    flow.order = {...?flow.order, ...initial};
    final details = initial['deliveryDetails'];
    if (details is Map) {
      flow.address = Map<String, String>.fromEntries(
        details.entries
            .where((entry) => entry.value != null)
            .map((entry) => MapEntry(entry.key.toString(), entry.value.toString())),
      );
    }
    flow.quantity =
        flow.quantity ?? (int.tryParse('${initial['quantity'] ?? ''}') ?? 100);
    flow.orderDate ??=
        DateTime.tryParse('${initial['createdAt'] ?? ''}') ?? DateTime.now();
  }

  int quantity(String id) => _orders[id]?.quantity ?? 100;
  double? unitPrice(String id) {
    final order = _orders[id]?.order;
    final price = order?['unitPrice'] ?? order?['baseUnitPrice'];
    return price is num ? price.toDouble() : null;
  }

  double? subtotal(String id) {
    final price = unitPrice(id);
    final order = _orders[id]?.order;
    if (price == null) return null;
    final quantity = this.quantity(id);
    final unitsPerOrder = order?['unitsPerOrder'];
    return price * quantity * (unitsPerOrder is num ? unitsPerOrder : 1);
  }

  double? discount(String id) {
    final order = _orders[id]?.order;
    final percent = order?['finalDiscountPercent'];
    final basePrice = order?['baseUnitPrice'] ?? order?['unitPrice'];
    final quantity = this.quantity(id);
    final units = order?['unitsPerOrder'];
    if (percent is! num || basePrice is! num) return null;
    final baseTotal = basePrice * quantity * (units is num ? units : 1);
    return baseTotal * percent / 100;
  }

  double? total(String id) {
    final order = _orders[id]?.order;
    final finalPrice = order?['finalPrice'];
    if (finalPrice is num) return finalPrice.toDouble();
    final base = subtotal(id);
    final savedDiscount = discount(id);
    return base == null ? null : base - (savedDiscount ?? 0);
  }
  Map<String, dynamic>? order(String id) => _orders[id]?.order;
  String? contactName(String id) => _orders[id]?.order?['fullName']?.toString();
  String? contactMobile(String id) => _orders[id]?.order?['mobile']?.toString();
  Map<String, String>? address(String id) => _orders[id]?.address;
  bool isPaid(String id) => _orders[id]?.paid ?? false;
  String? paymentMethod(String id) => _orders[id]?.paymentMethod;
  String? paymentReference(String id) => _orders[id]?.paymentReference;
  DateTime orderDate(String id) => _orders[id]?.orderDate ?? DateTime.now();

  void setQuantity(String id, int value) {
    final flow = _orders[id]!;
    if (flow.paid) return;
    flow.quantity = value < 0 ? 0 : value;
    notifyListeners();
  }

  void setAddress(String id, Map<String, String> value) {
    _orders[id]!.address = Map.unmodifiable(value);
    notifyListeners();
  }

  void setPayment(String id, String method, {String? reference}) {
    final flow = _orders[id]!;
    flow.paid = true;
    flow.paymentMethod = method;
    flow.paymentReference = reference;
    notifyListeners();
  }
}

class _OrderFlow {
  Map<String, dynamic>? order;
  int? quantity;
  Map<String, String>? address;
  bool paid = false;
  String? paymentMethod;
  String? paymentReference;
  DateTime? orderDate;
}
