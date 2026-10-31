import 'package:flutter/material.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const _faqs = <(String, String)>[
    (
      'When is a group deal unlocked?',
      'The deal unlocks when enough eligible customers join before its deadline. The campaign page shows the live count and applicable price tier.'
    ),
    (
      'Do I pay when I join a campaign?',
      'No. Joining reserves your place. If the campaign qualifies, you receive your own order to confirm with the seller.'
    ),
    (
      'What happens if a campaign expires?',
      'A campaign that misses its minimum buyer count expires. No order is created and no payment is collected.'
    ),
    (
      'Can I leave a campaign after joining?',
      'Campaign memberships are currently final for this MVP. Contact the seller through the campaign details if you need help.'
    ),
    (
      'How do I become a seller?',
      'Open Sell with BuyTogether in your profile and submit your showroom details. Seller tools become available after admin verification.'
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('Help and support'),
            backgroundColor: const Color(0xffF6F7F5)),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('How can we help?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          const Text('Answers to common questions about group buying.'),
          const SizedBox(height: 14),
          ..._faqs.map((faq) => Card(
                color: Colors.white,
                child: ExpansionTile(
                  title: Text(faq.$1,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [Text(faq.$2)],
                ),
              )),
          const SizedBox(height: 12),
          const Card(
            color: Colors.white,
            child: ListTile(
              leading: Icon(Icons.support_agent_outlined),
              title: Text('Need more help?'),
              subtitle: Text(
                  'For a campaign or order question, contact the seller shown on its details page.'),
            ),
          ),
        ]),
      );
}
