const automobileBuyingFlowEnabled = bool.fromEnvironment(
  'AUTOMOBILE_BUYING_FLOW',
  defaultValue: true,
);

const categoryFlows = <String, String>{
  'automobile': 'automobile_buying_v1',
};

const automobileFlowStatuses = <String>[
  'BOOKING_RECEIVED',
  'PLAN_SELECTED',
  'CAR_CONFIGURED',
  'ON_ROAD_PRICE_SET',
  'LOAN_APPLIED',
  'BANK_APPROVED',
  'PAPERWORK_VERIFIED',
  'TOKEN_CONFIRMED',
  'INSURANCE_COMPLETED',
  'RTO_COMPLETED',
  'VEHICLE_ALLOTTED',
  'PDI_COMPLETED',
  'DELIVERED',
];

const automobileFlowLabels = <String>[
  'Booking received',
  'Plan selection',
  'Car configuration',
  'On-road price',
  'Loan application',
  'Bank approval',
  'Paperwork verification',
  'Token confirmation',
  'Insurance',
  'RTO registration',
  'Vehicle allotment',
  'Pre-delivery inspection',
  'Delivery',
];

bool isAutomobileCategory(dynamic category) {
  if (category is! Map) return false;
  final slug = category['slug']?.toString().trim().toLowerCase();
  final name = category['name']?.toString().trim().toLowerCase();
  return slug == 'automobile' || name == 'automobile';
}
