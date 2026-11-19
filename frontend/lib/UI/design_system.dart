import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_colors.dart';

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 22;
  static const double pill = 999;
}

class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 220);
  static const Curve curve = Curves.easeOutCubic;
}

class AppIcons {
  static const IconData home = LucideIcons.house;
  static const IconData explore = LucideIcons.search;
  static const IconData groups = LucideIcons.usersRound;
  static const IconData orders = LucideIcons.receiptText;
  static const IconData notifications = LucideIcons.bell;
  static const IconData profile = LucideIcons.userRound;
  static const IconData plus = LucideIcons.plus;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData chevronLeft = LucideIcons.chevronLeft;
  static const IconData arrowRight = LucideIcons.arrowRight;
  static const IconData arrowLeft = LucideIcons.arrowLeft;
  static const IconData search = LucideIcons.search;
  static const IconData filter = LucideIcons.slidersHorizontal;
  static const IconData mapPin = LucideIcons.mapPin;
  static const IconData clock = LucideIcons.clock3;
  static const IconData calendar = LucideIcons.calendarDays;
  static const IconData sparkles = LucideIcons.sparkles;
  static const IconData shieldCheck = LucideIcons.shieldCheck;
  static const IconData badgeCheck = LucideIcons.badgeCheck;
  static const IconData handshake = LucideIcons.handshake;
  static const IconData package = LucideIcons.package;
  static const IconData wallet = LucideIcons.wallet;
  static const IconData percent = LucideIcons.percent;
  static const IconData ticket = LucideIcons.ticketPercent;
  static const IconData share = LucideIcons.share2;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData inbox = LucideIcons.inbox;
  static const IconData alert = LucideIcons.circleAlert;
  static const IconData info = LucideIcons.circleHelp;
  static const IconData logout = LucideIcons.logOut;
  static const IconData check = LucideIcons.check;
  static const IconData checkCircle = LucideIcons.circleCheck;
  static const IconData closeCircle = LucideIcons.circleAlert;
  static const IconData mail = LucideIcons.mail;
  static const IconData lock = LucideIcons.lockKeyhole;
  static const IconData key = LucideIcons.keyRound;
  static const IconData user = LucideIcons.circleUserRound;
  static const IconData eye = LucideIcons.eye;
  static const IconData eyeOff = LucideIcons.eyeOff;
  static const IconData tag = LucideIcons.tag;
  static const IconData gift = LucideIcons.gift;
  static const IconData star = LucideIcons.star;
  static const IconData warning = LucideIcons.triangleAlert;
}

class AppNavigation {
  static const List<String> tabRoutes = [
    '/home',
    '/slots',
    '/groups',
    '/notifications',
    '/profile',
  ];

  static void go(BuildContext context, int index) {
    if (index < 0 || index >= tabRoutes.length) return;
    final route = tabRoutes[index];
    if (ModalRoute.of(context)?.settings.name == route) return;
    Navigator.of(context).pushNamed(
      route,
      arguments: index == 1
          ? <String, dynamic>{'categoryId': '', 'name': 'All slots'}
          : null,
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44, this.showShadow = true});

  final double size;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.normal,
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.royalBlueColor, AppColors.tealAccent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.royalBlueColor.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                )
              ]
            : null,
      ),
      child: Icon(
        AppIcons.handshake,
        color: Colors.white,
        size: size * 0.52,
      ),
    );
  }
}

class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin = EdgeInsets.zero,
    this.color = AppColors.surface,
    this.borderRadius = AppRadius.lg,
    this.borderColor = AppColors.borderColor,
    this.showBorder = true,
    this.tooltip,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color color;
  final double borderRadius;
  final Color borderColor;
  final bool showBorder;
  final String? tooltip;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.borderRadius);
    final card = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      margin: widget.margin,
      transform: Matrix4.diagonal3Values(
        _hovered && widget.onTap != null ? 1.012 : 1.0,
        _hovered && widget.onTap != null ? 1.012 : 1.0,
        1,
      ),
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: radius,
        border: widget.showBorder
            ? Border.all(color: widget.borderColor, width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: AppColors.navyColor.withValues(
              alpha: _hovered && widget.onTap != null ? 0.12 : 0.045,
            ),
            blurRadius: _hovered && widget.onTap != null ? 26 : 14,
            offset: Offset(0, _hovered && widget.onTap != null ? 10 : 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          splashColor: AppColors.royalBlueColor.withValues(alpha: 0.08),
          highlightColor: AppColors.royalBlueColor.withValues(alpha: 0.04),
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );

    final hovered = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: card,
    );
    if (widget.tooltip == null) return hovered;
    return Tooltip(message: widget.tooltip!, child: hovered);
  }
}

enum AppButtonVariant { primary, secondary, subtle, danger }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
    this.expanded = false,
    this.height = 50,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool loading;
  final bool expanded;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final foreground = switch (variant) {
      AppButtonVariant.primary => Colors.white,
      AppButtonVariant.secondary => AppColors.navyColor,
      AppButtonVariant.subtle => AppColors.royalBlueColor,
      AppButtonVariant.danger => Colors.white,
    };
    final background = switch (variant) {
      AppButtonVariant.primary => AppColors.navyColor,
      AppButtonVariant.secondary => AppColors.surface,
      AppButtonVariant.subtle => AppColors.royalSoft,
      AppButtonVariant.danger => AppColors.errorColor,
    };
    final border = switch (variant) {
      AppButtonVariant.secondary => AppColors.borderColor,
      AppButtonVariant.subtle => Colors.transparent,
      _ => null,
    };
    final child = loading
        ? SizedBox.square(
            dimension: compact ? 18 : 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: foreground,
            ),
          )
        : Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 17 : 19),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 13 : 14.5,
                ),
              ),
            ],
          );

    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(expanded ? double.infinity : 0, compact ? 38 : height),
      ),
      fixedSize: expanded
          ? WidgetStatePropertyAll(Size(double.infinity, compact ? 38 : height))
          : null,
      padding: WidgetStatePropertyAll(
        compact
            ? const EdgeInsets.symmetric(horizontal: AppSpacing.md)
            : const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return AppColors.borderColor;
        }
        if (states.contains(WidgetState.hovered)) {
          return switch (variant) {
            AppButtonVariant.primary => AppColors.royalBlueColor,
            AppButtonVariant.secondary => AppColors.royalSoft,
            AppButtonVariant.subtle => AppColors.royalSoft.withValues(alpha: 0.7),
            AppButtonVariant.danger => AppColors.errorColor.withValues(alpha: 0.88),
          };
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.all(foreground),
      overlayColor: WidgetStateProperty.all(
        AppColors.surface.withValues(alpha: 0.18),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? AppRadius.sm : AppRadius.md),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
      ),
      elevation: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered) ? 3 : 0,
      ),
      shadowColor: WidgetStateProperty.all(
        AppColors.royalBlueColor.withValues(alpha: 0.2),
      ),
      animationDuration: AppMotion.fast,
    );

    final button = switch (variant) {
      AppButtonVariant.secondary || AppButtonVariant.subtle => OutlinedButton(
          onPressed: enabled ? onPressed : null,
          style: style,
          child: child,
        ),
      _ => FilledButton(
          onPressed: enabled ? onPressed : null,
          style: style,
          child: child,
        ),
    };
    return SizedBox(
      width: expanded ? double.infinity : null,
      child: button,
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color = AppColors.navyColor,
    this.backgroundColor = AppColors.surface,
    this.size = 42,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color color;
  final Color backgroundColor;
  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final button = Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size / 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(size / 2),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: size * 0.47, color: color),
                if (badge)
                  Positioned(
                    right: size * 0.19,
                    top: size * 0.18,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.warningColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(button: true, label: tooltip, child: button);
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.icon,
    this.hintText,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.validator,
    this.onSubmitted,
    this.onChanged,
    this.autofocus = false,
    this.maxLines = 1,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController? controller;
  final IconData? icon;
  final String? hintText;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final void Function(String)? onSubmitted;
  final void Function(String)? onChanged;
  final bool autofocus;
  final int maxLines;
  final int? maxLength;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      autofocus: autofocus,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction:
          onSubmitted == null ? TextInputAction.next : TextInputAction.search,
      validator: validator,
      onFieldSubmitted: onSubmitted,
      onChanged: onChanged,
      style: const TextStyle(
        color: AppColors.textColor,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        counterText: '',
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 19, color: AppColors.mutedTextColor),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.royalBlueColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.errorColor, width: 1.5),
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.mutedTextColor,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && actionLabel!.isNotEmpty)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                minimumSize: const Size(0, 36),
              ),
              child: Row(
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      color: AppColors.royalBlueColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    AppIcons.chevronRight,
                    size: 15,
                    color: AppColors.royalBlueColor,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color = AppColors.tealAccent,
    this.backgroundColor = AppColors.tealSoft,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class AppProgress extends StatelessWidget {
  const AppProgress({
    super.key,
    required this.value,
    this.color = AppColors.royalBlueColor,
    this.backgroundColor = AppColors.borderColor,
    this.height = 8,
    this.label,
    this.trailing,
  });

  final double value;
  final Color color;
  final Color backgroundColor;
  final double height;
  final String? label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final progress = value.clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null || trailing != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (label != null)
                  Text(
                    label!,
                    style: const TextStyle(
                      color: AppColors.mutedTextColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: TextStyle(
                      color: color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: progress),
          duration: AppMotion.normal,
          curve: AppMotion.curve,
          builder: (context, animatedValue, _) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: animatedValue,
              minHeight: height,
              color: color,
              backgroundColor: backgroundColor,
            ),
          ),
        ),
      ],
    );
  }
}

class AppStateView extends StatelessWidget {
  const AppStateView({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
    this.error = false,
  });

  final IconData icon;
  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.88, end: 1),
              duration: AppMotion.normal,
              curve: AppMotion.curve,
              builder: (context, scale, _) => Transform.scale(
                scale: scale,
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: error ? AppColors.errorSoft : AppColors.royalSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: error ? AppColors.errorColor : AppColors.royalBlueColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textColor,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.mutedTextColor,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: actionLabel!,
                onPressed: onAction,
                variant: AppButtonVariant.secondary,
                compact: true,
                icon: AppIcons.refresh,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AppSkeletonList extends StatelessWidget {
  const AppSkeletonList({super.key, this.count = 4, this.itemHeight = 116});

  final int count;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => _SkeletonCard(height: itemHeight),
    );
  }
}

class _SkeletonCard extends StatefulWidget {
  const _SkeletonCard({required this.height});

  final double height;

  @override
  State<_SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<_SkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final opacity = 0.45 + _controller.value * 0.25;
        return Container(
          height: widget.height,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.borderColor),
          ),
          child: Row(
            children: [
              _SkeletonBlock(
                width: 58,
                height: 58,
                borderRadius: AppRadius.md,
                opacity: opacity,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonBlock(width: 150, height: 12, opacity: opacity),
                    const SizedBox(height: AppSpacing.sm),
                    _SkeletonBlock(width: 100, height: 10, opacity: opacity),
                    const Spacer(),
                    _SkeletonBlock(
                      height: 7,
                      opacity: opacity,
                      borderRadius: AppRadius.pill,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({
    required this.opacity,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 6,
  });

  final double opacity;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.borderColor.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.borderColor)),
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        elevation: 0,
        selectedItemColor: AppColors.navyColor,
        unselectedItemColor: AppColors.mutedTextColor,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        items: const [
          BottomNavigationBarItem(icon: Icon(AppIcons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(AppIcons.explore), label: 'Explore'),
          BottomNavigationBarItem(icon: Icon(AppIcons.groups), label: 'Groups'),
          BottomNavigationBarItem(
            icon: Icon(AppIcons.notifications),
            label: 'Updates',
          ),
          BottomNavigationBarItem(icon: Icon(AppIcons.profile), label: 'Profile'),
        ],
      ),
    );
  }
}

class SuccessSheet extends StatelessWidget {
  const SuccessSheet({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel = 'Done',
    this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          AppSpacing.md,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.4, end: 1),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                builder: (context, scale, _) => Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: AppColors.successSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.checkCircle,
                      size: 40,
                      color: AppColors.successColor,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textColor,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.mutedTextColor,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: actionLabel,
              onPressed: onAction ?? () => Navigator.pop(context),
              expanded: true,
            ),
          ],
        ),
      ),
    );
  }
}
