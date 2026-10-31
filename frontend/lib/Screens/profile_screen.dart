import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response =
          await ApiClient.instance.get<Map<String, dynamic>>('/users/me');
      if (mounted) setState(() => _user = response.data);
    } catch (_) {
      if (mounted) setState(() => _user = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('My profile'),
            backgroundColor: const Color(0xffF6F7F5)),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  color: const Color(0xff0A4F36),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                const CircleAvatar(
                    radius: 27,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.person_outline,
                        color: AppColors.primaryGreenColor, size: 30)),
                const SizedBox(width: 13),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          _user?['fullName']?.toString() ??
                              'BuyTogether member',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 17)),
                      Text(_user?['email']?.toString() ?? '',
                          style: const TextStyle(
                              color: Color(0xffD5E8DC), fontSize: 12)),
                      if (_user == null)
                        TextButton(
                            onPressed: () => Navigator.pushNamed(context, '/'),
                            child: const Text('Log in',
                                style: TextStyle(color: Colors.white)))
                    ]))
              ])),
          const SizedBox(height: 18),
          const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text('YOUR ACTIVITY',
                  style: TextStyle(
                      color: Color(0xff7D867F),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: .6))),
          _tile(Icons.groups_outlined, 'My groups',
              () => Navigator.pushNamed(context, '/groups')),
          _tile(Icons.receipt_long_outlined, 'My orders',
              () => Navigator.pushNamed(context, '/orders')),
          _tile(Icons.favorite_border, 'Wishlist',
              () => Navigator.pushNamed(context, '/wishlist')),
          _tile(Icons.location_on_outlined, 'Addresses',
              () => Navigator.pushNamed(context, '/user/address')),
          _tile(Icons.help_outline, 'Help and support',
              () => Navigator.pushNamed(context, '/help')),
          const SizedBox(height: 18),
          const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text('SELL WITH US',
                  style: TextStyle(
                      color: Color(0xff7D867F),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: .6))),
          _tile(Icons.storefront_outlined, 'Seller registration and dashboard',
              () => Navigator.pushNamed(context, '/seller')),
          if ((_user?['roles'] as List? ?? const [])
              .any((role) => role == 'ADMIN' || role == 'SUPER_ADMIN')) ...[
            const SizedBox(height: 18),
            _tile(Icons.admin_panel_settings_outlined, 'Admin console',
                () => Navigator.pushNamed(context, '/admin')),
          ],
          const SizedBox(height: 18),
          _tile(
              Icons.logout,
              'Log out',
              () => showDialog(
                  context: context, builder: (_) => const _LogoutDialog())),
        ]),
      );
  Widget _tile(IconData icon, String title, VoidCallback onTap) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
          leading: Icon(icon, color: AppColors.primaryGreenColor),
          title: Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          trailing: const Icon(Icons.chevron_right, color: Color(0xff8B938D)),
          onTap: onTap));
}

class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();
  static const _storage = FlutterSecureStorage();
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign in again any time.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.post('/auth/logout');
                } catch (_) {}
                await _storage.delete(key: 'accessToken');
                await _storage.delete(key: 'refreshToken');
                if (context.mounted)
                  Navigator.of(context)
                      .pushNamedAndRemoveUntil('/', (_) => false);
              },
              child: const Text('Log out'))
        ],
      );
}
