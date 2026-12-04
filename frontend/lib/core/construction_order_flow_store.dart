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
    flow.quantity =
        flow.quantity ?? (int.tryParse('${initial['quantity'] ?? ''}') ?? 100);
    flow.orderDate ??=
        DateTime.tryParse('${initial['createdAt'] ?? ''}') ?? DateTime.now();
  }

  int quantity(String id) => _orders[id]?.quantity ?? 100;
  double subtotal(String id) => quantity(id) * 220.0;
  double discount(String id) => subtotal(id) * .03;
  double total(String id) => subtotal(id) - discount(id);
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
