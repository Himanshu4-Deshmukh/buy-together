import 'package:flutter/material.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});
  static const _faqs = <(String, String)>[
    ('How does a slot work?', 'A customer starts a buying period for a product. Other customers can join until it ends. The creator is automatically the first participant.'),
    ('How does the discount work?', 'Your discount grows every day during the buying period. Your final discount appears in My Bookings within seven days after it ends.'),
    ('Can I leave a slot?', 'Yes. You can leave while the buying period is open.'),
    ('What happens when the buying period ends?', 'The slot closes automatically. Each participant receives a booking and a notice when the final discount is ready.'),
    ('Where do I find my booking?', 'Open My Bookings from the home screen after the buying period ends.'),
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
