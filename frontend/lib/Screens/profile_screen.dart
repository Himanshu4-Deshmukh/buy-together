import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../Services/Providers/auth.provider.dart';
import '../ui/design_system.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _load() async {
    await AuthProvider.of(context).refreshProfile();
  }

  String _initials(Map<String, dynamic>? user) {
    final name = user?['fullName']?.toString().trim() ?? '';
    if (name.isEmpty) return 'BT';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Color _roleColor(UserRole role) => switch (role) {
        UserRole.superAdmin => Colors.purple,
        UserRole.admin => Colors.red,
        UserRole.seller => Colors.orange,
        UserRole.automobileAdmin => Colors.indigo,
        UserRole.automobileDealer => Colors.teal,
        UserRole.customer => Colors.green,
      };

  Widget _tile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: AppColors.emeraldLight, size: 18),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.headingColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(
                AppIcons.chevronRight,
                size: 17,
                color: AppColors.bodyColor,
              ),
            ],
          ),
        ),
      );

  Widget _divider() => const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Divider(height: 1),
      );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(
        title: const Text('My profile'),
        actions: [
          AppIconButton(
            icon: AppIcons.refresh,
            tooltip: 'Refresh profile',
            onPressed: _load,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        currentIndex: 4,
        onTap: (index) => AppNavigation.go(context, index),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          100,
        ),
        children: [
          _profileHeader(auth),
          const SizedBox(height: AppSpacing.xl),
          _profileMenu(auth),
          const SizedBox(height: AppSpacing.xl),
          const Center(
            child: Text(
              'BuyTogether · Buy together, save together',
              style: TextStyle(color: AppColors.bodyColor, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileHeader(AuthProvider auth) {
    final user = auth.userProfile;
    final authenticated = user != null;
    final role = auth.role ?? UserRole.customer;
    final isAuth = auth.authToken != null && user != null;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          colors: [AppColors.dark, AppColors.emeraldDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppColors.goldHairline.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.38)),
            ),
            child: Center(
              child: auth.isLoading
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _initials(user),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAuth
                      ? (user['fullName']?.toString() ?? 'BuyTogether member')
                      : 'BuyTogether member',
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontFamily: AppFonts.display,
                    fontVariations: <FontVariation>[FontVariation('wght', 600)],
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isAuth
                      ? (user['email']?.toString() ?? '')
                      : 'Sign in to sync your groups and orders',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.goldPale,
                    fontSize: 12,
                  ),
                ),
                if (!authenticated && !auth.isLoading) ...[
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton(
                    onPressed: () => Navigator.pushNamed(context, '/'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.emerald,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    child: const Text(
                      'Log in',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isAuth)
            StatusPill(
              label: auth.roleLabel,
              icon: AppIcons.badgeCheck,
              color: Colors.white,
              backgroundColor: _roleColor(role).withValues(alpha: 0.2),
              compact: true,
            ),
        ],
      ),
    );
  }

  Widget _profileMenu(AuthProvider auth) {
    final isAdmin = auth.isAdmin;

    // Renamed items based on requirements
    final List<Widget> menuItems = isAdmin
        ? [
            _buildNavTile(
              icon: AppIcons.admin,
              title: 'Admin console',
              subtitle: 'Manage listings, slots and users',
              onTap: () => Navigator.pushNamed(context, '/admin'),
            ),
            _buildNavTile(
              icon: AppIcons.slots,
              title: 'My slots',
              subtitle: 'Slots you joined or created',
              onTap: () => Navigator.pushNamed(context, '/slots/mine'),
            ),
            _buildNavTile(
              icon: AppIcons.bookings,
              title: 'My bookings',
              subtitle: 'Your bookings and final discounts',
              onTap: () => Navigator.pushNamed(context, '/bookings'),
            ),
            _buildNavTile(
              icon: AppIcons.mapPin,
              title: 'Manage your delivery addresses',
              subtitle: 'Manage where your group orders arrive',
              onTap: () => Navigator.pushNamed(context, '/user/address'),
            ),
          ]
        : [
            _buildNavTile(
              icon: AppIcons.slots,
              title: 'My slots',
              subtitle: 'Slots you joined or created',
              onTap: () => Navigator.pushNamed(context, '/slots/mine'),
            ),
            _buildNavTile(
              icon: AppIcons.bookings,
              title: 'My bookings',
              subtitle: 'Your bookings and final discounts',
              onTap: () => Navigator.pushNamed(context, '/bookings'),
            ),
            _buildNavTile(
              icon: AppIcons.wallet,
              title: 'My Token Payments',
              subtitle: 'Pay token amounts and view receipts',
              onTap: () => Navigator.pushNamed(context, '/token-payments'),
            ),
            _buildNavTile(
              icon: AppIcons.mapPin,
              title: 'Manage your delivery addresses',
              subtitle: 'Manage where your group orders arrive',
              onTap: () => Navigator.pushNamed(context, '/user/address'),
            ),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xl),
        const Text(
          'YOUR ACTIVITY',
          style: TextStyle(
            color: AppColors.bodyColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ...menuItems,
        const SizedBox(height: AppSpacing.xl),
        const Text(
          'SUPPORT',
          style: TextStyle(
            color: AppColors.bodyColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            children: [
              _tile(
                icon: AppIcons.info,
                title: 'Help and support',
                subtitle: 'How group buying works',
                onTap: () => Navigator.pushNamed(context, '/help'),
              ),
              _divider(),
              _tile(
                icon: AppIcons.sparkles,
                title: 'Take the tour',
                subtitle: 'See the BuyTogether journey again',
                onTap: () => Navigator.pushNamed(context, '/onboarding'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          onTap: () => showDialog(
            context: context,
            builder: (_) => const _LogoutDialog(),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          color: AppColors.errorSoft,
          borderColor: AppColors.error.withValues(alpha: 0.14),
          child: const Row(
            children: [
              Icon(AppIcons.logout, color: AppColors.error, size: 20),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Log out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              Icon(AppIcons.chevronRight, size: 17, color: AppColors.error),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Widget _buildNavTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      _tile(icon: icon, title: title, subtitle: subtitle, onTap: onTap);
}

class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign in again any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Log out',
            compact: true,
            variant: AppButtonVariant.danger,
            onPressed: () async {
              await AuthProvider.of(context).logout();
              if (context.mounted) {
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
          ),
        ],
      );
}
