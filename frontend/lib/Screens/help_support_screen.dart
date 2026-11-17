import 'package:flutter/material.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});
  static const _faqs = <(String, String)>[
    ('How does a slot work?', 'A customer creates a slot with product details, quantity per user, city, and a closing deadline. The creator is automatically the first participant.'),
    ('How is the discount decided?', 'The discount grows with participant count using the configured discount tiers. The final discount is fixed when the slot closes.'),
    ('Can I leave a slot?', 'Yes. You can leave while the slot is open and before its deadline.'),
    ('What happens at the deadline?', 'The slot closes automatically. Each participant receives a booking and an in-app notification with the final discount.'),
    ('Where do I find my booking?', 'Open My Bookings from the home screen after the slot deadline.'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Help and support')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Group bookings', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ..._faqs.map((entry) => Card(child: ExpansionTile(title: Text(entry.$1, style: const TextStyle(fontWeight: FontWeight.w600)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18), children: [Text(entry.$2)]))),
        ]),
      );
}
