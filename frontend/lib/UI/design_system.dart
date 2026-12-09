import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_colors.dart';
export '../app_colors.dart';

class AppFonts {
  static const String body = 'Catamaran';
  static const String display = 'Catamaran';
}

/// 8px spacing grid. Use these instead of ad-hoc pixel values.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double section = 40;
  static const double hero = 64;
  static const double maxContentWidth = 1200;
}

class AppDimensions {
  static const double homeFeatureCardHeight = 112;
}

class AppRadius {
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 18;
  static const double pill = 999;
}

class AppElevation {
  static final List<BoxShadow> soft = [
    BoxShadow(
      color: AppColors.shadowWarm.withValues(alpha: 0.06),
      blurRadius: 14,
      offset: Offset(0, 5),
    ),
  ];

  static final List<BoxShadow> raised = [
    BoxShadow(
      color: AppColors.shadowWarm.withValues(alpha: 0.10),
      blurRadius: 26,
      offset: Offset(0, 10),
    ),
  ];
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
  static const IconData admin = LucideIcons.shieldCheck;
  static const IconData profile = LucideIcons.userRound;
  static const IconData slots = LucideIcons.package;
  static const IconData bookings = LucideIcons.ticketPercent;
  static const IconData plus = LucideIcons.plus;
  static const IconData chevronRight = LucideIcons.chevronRight;
  static const IconData chevronLeft = LucideIcons.chevronLeft;
  static const IconData arrowRight = LucideIcons.arrowRight;
  static const IconData arrowLeft = LucideIcons.arrowLeft;
  static const IconData search = LucideIcons.search;
  static const IconData filter = LucideIcons.slidersHorizontal;
  static const IconData mapPin = LucideIcons.mapPin;
  static const IconData car = LucideIcons.carFront;
  static const IconData smartphone = LucideIcons.smartphone;
  static const IconData buildingMaterials = LucideIcons.brickWall;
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
  static const IconData users = LucideIcons.users;
  static const IconData sellers = LucideIcons.usersRound;
  static const IconData products = LucideIcons.box;
  static const IconData eye = LucideIcons.eye;
  static const IconData eyeOff = LucideIcons.eyeOff;
  static const IconData tag = LucideIcons.tag;
  static const IconData gift = LucideIcons.gift;
  static const IconData star = LucideIcons.star;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData category = LucideIcons.folder;
  static const IconData product = LucideIcons.box;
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
          colors: [AppColors.emerald, AppColors.emeraldLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppColors.goldHairline, width: 1),
        boxShadow: showShadow ? AppElevation.soft : null,
      ),
      child: Icon(
        AppIcons.handshake,
        color: AppColors.gold,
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
    this.borderColor = AppColors.stone,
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
        boxShadow: _hovered && widget.onTap != null
            ? AppElevation.raised
            : AppElevation.soft,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          splashColor: AppColors.gold.withValues(alpha: 0.12),
          highlightColor: AppColors.gold.withValues(alpha: 0.06),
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

enum AppButtonVariant { primary, secondary, premium, subtle, danger }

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
      AppButtonVariant.primary => AppColors.ivory,
      AppButtonVariant.secondary => AppColors.emerald,
      AppButtonVariant.premium => AppColors.dark,
      AppButtonVariant.subtle => AppColors.emerald,
      AppButtonVariant.danger => Colors.white,
    };
    final background = switch (variant) {
      AppButtonVariant.primary => AppColors.emerald,
      AppButtonVariant.secondary => AppColors.surface,
      AppButtonVariant.premium => AppColors.gold,
      AppButtonVariant.subtle => AppColors.goldSoft,
      AppButtonVariant.danger => AppColors.error,
    };
    final border = switch (variant) {
      AppButtonVariant.secondary => AppColors.goldHairline,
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
                  fontFamily: AppFonts.body,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 13 : 14,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          );

    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(expanded ? double.infinity : 0, compact ? 44 : height),
      ),
      fixedSize: expanded
          ? WidgetStatePropertyAll(Size(double.infinity, compact ? 44 : height))
          : null,
      padding: WidgetStatePropertyAll(
        compact
            ? const EdgeInsets.symmetric(horizontal: AppSpacing.md)
            : const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return AppColors.stone;
        }
        if (states.contains(WidgetState.hovered)) {
          return switch (variant) {
            AppButtonVariant.primary => AppColors.emeraldDark,
            AppButtonVariant.secondary => AppColors.goldSoft,
            AppButtonVariant.premium => AppColors.goldDeep,
            AppButtonVariant.subtle =>
              AppColors.goldSoft.withValues(alpha: 0.7),
            AppButtonVariant.danger => AppColors.error.withValues(alpha: 0.88),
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
          borderRadius:
              BorderRadius.circular(compact ? AppRadius.sm : AppRadius.md),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
      ),
      elevation: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered) ? 3 : 0,
      ),
      shadowColor: WidgetStateProperty.all(
        AppColors.shadowWarm.withValues(alpha: 0.12),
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
    this.color = AppColors.emerald,
    this.backgroundColor = AppColors.surface,
    this.size = 44,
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
                        color: AppColors.warning,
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
        color: AppColors.headingColor,
        fontFamily: AppFonts.body,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        counterText: '',
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 19, color: AppColors.bodyColor),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.goldDeep, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),
    );
  }
}

enum AppSearchSuggestionKind { group, brand, product }

class AppSearchSuggestion {
  const AppSearchSuggestion({
    required this.kind,
    required this.label,
    required this.subtitle,
    required this.value,
  });

  final AppSearchSuggestionKind kind;
  final String label;
  final String subtitle;
  final String value;
}

class AppSearchAutocomplete extends StatelessWidget {
  const AppSearchAutocomplete({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.optionsBuilder,
    required this.onSubmitted,
    required this.onSuggestionSelected,
    this.hintText = 'Search products, brands or groups',
    this.suffixIcon,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Iterable<AppSearchSuggestion> Function(TextEditingValue value)
      optionsBuilder;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<AppSearchSuggestion> onSuggestionSelected;
  final String hintText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<AppSearchSuggestion>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: optionsBuilder,
      displayStringForOption: (option) => option.label,
      onSelected: onSuggestionSelected,
      fieldViewBuilder:
          (context, fieldController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: fieldController,
          focusNode: focusNode,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (value) {
            onSubmitted(value);
            onFieldSubmitted();
          },
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const Icon(AppIcons.search, size: 20),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: const BorderSide(color: AppColors.stone),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: const BorderSide(color: AppColors.stone),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide:
                  const BorderSide(color: AppColors.goldDeep, width: 1.5),
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        final width = (MediaQuery.sizeOf(context).width - AppSpacing.lg * 2)
            .clamp(260.0, 460.0)
            .toDouble();
        return Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: Material(
              color: AppColors.surface,
              elevation: 8,
              shadowColor: AppColors.emerald.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: _buildOptionRows(
                    onSelected,
                    options,
                    controller.text,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildOptionRows(
    void Function(AppSearchSuggestion) onSelected,
    Iterable<AppSearchSuggestion> options,
    String query,
  ) {
    final rows = <Widget>[];
    for (final kind in AppSearchSuggestionKind.values) {
      final section = options.where((option) => option.kind == kind).toList();
      if (section.isEmpty) continue;
      rows.add(_sectionHeader(_kindLabel(kind)));
      for (final option in section) {
        rows.add(_optionTile(option, query, onSelected));
      }
    }
    return rows;
  }

  Widget _sectionHeader(String label) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        color: AppColors.goldSoft,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: AppColors.emerald,
          ),
        ),
      );

  Widget _optionTile(
    AppSearchSuggestion option,
    String query,
    void Function(AppSearchSuggestion) onSelected,
  ) {
    final color = _kindColor(option.kind);
    return ListTile(
      onTap: () => onSelected(option),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(_kindIcon(option.kind), size: 17, color: color),
      ),
      title: RichText(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        text: _highlightedText(option.label, query),
      ),
      subtitle: Text(
        option.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: AppColors.bodyColor),
      ),
      trailing: const Icon(
        AppIcons.chevronRight,
        size: 16,
        color: AppColors.bodyColor,
      ),
    );
  }

  TextSpan _highlightedText(String label, String query) {
    const baseStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: AppColors.headingColor,
    );
    final needle = query.trim().toLowerCase();
    final start = needle.isEmpty ? -1 : label.toLowerCase().indexOf(needle);
    if (start < 0) return TextSpan(text: label, style: baseStyle);
    final end = start + needle.length;
    return TextSpan(
      style: baseStyle,
      children: [
        TextSpan(text: label.substring(0, start)),
        TextSpan(
          text: label.substring(start, end),
          style: baseStyle.copyWith(
            color: AppColors.emeraldLight,
            fontWeight: FontWeight.w800,
          ),
        ),
        TextSpan(text: label.substring(end)),
      ],
    );
  }

  String _kindLabel(AppSearchSuggestionKind kind) {
    switch (kind) {
      case AppSearchSuggestionKind.group:
        return 'GROUPS';
      case AppSearchSuggestionKind.brand:
        return 'BRANDS';
      case AppSearchSuggestionKind.product:
        return 'PRODUCTS';
    }
  }

  IconData _kindIcon(AppSearchSuggestionKind kind) {
    switch (kind) {
      case AppSearchSuggestionKind.group:
        return AppIcons.groups;
      case AppSearchSuggestionKind.brand:
        return AppIcons.tag;
      case AppSearchSuggestionKind.product:
        return AppIcons.package;
    }
  }

  Color _kindColor(AppSearchSuggestionKind kind) {
    switch (kind) {
      case AppSearchSuggestionKind.group:
        return AppColors.success;
      case AppSearchSuggestionKind.brand:
        return AppColors.emeraldLight;
      case AppSearchSuggestionKind.product:
        return AppColors.emerald;
    }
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
                    color: AppColors.headingColor,
                    fontFamily: AppFonts.display,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    fontVariations: <FontVariation>[FontVariation('wght', 600)],
                    letterSpacing: -0.4,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.bodyColor,
                      fontSize: 13,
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
                      color: AppColors.emeraldLight,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    AppIcons.chevronRight,
                    size: 15,
                    color: AppColors.emeraldLight,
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
    this.color = AppColors.success,
    this.backgroundColor = AppColors.successSoft,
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
    this.color = AppColors.emerald,
    this.backgroundColor = AppColors.stone,
    this.height = 8,
    this.label,
    this.trailing,
    this.target,
  });

  final double value;
  final Color color;
  final Color backgroundColor;
  final double height;
  final String? label;
  final String? trailing;

  /// Optional goal position between 0 and 1, drawn as a gold marker.
  final double? target;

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
                      color: AppColors.bodyColor,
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
        LayoutBuilder(
          builder: (context, constraints) {
            final bar = TweenAnimationBuilder<double>(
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
            );
            if (target == null) return bar;
            final markerX =
                (target!.clamp(0.0, 1.0) * constraints.maxWidth).toDouble();
            return Stack(
              alignment: Alignment.centerLeft,
              children: [
                bar,
                Positioned(
                  left: markerX - 1.5,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: AppColors.goldDeep,
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.surface.withValues(alpha: 0.8),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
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
                    color: error ? AppColors.errorSoft : AppColors.goldSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: error ? AppColors.error : AppColors.emeraldLight,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.headingColor,
                fontFamily: AppFonts.display,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontVariations: <FontVariation>[FontVariation('wght', 600)],
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.bodyColor,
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

class AppLoadingState extends StatelessWidget {
  const AppLoadingState({super.key, this.message = 'Getting things ready'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.emerald, AppColors.emeraldLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.goldHairline),
                boxShadow: AppElevation.soft,
              ),
              child: const Icon(
                AppIcons.handshake,
                color: AppColors.gold,
                size: 28,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  backgroundColor: AppColors.goldSoft,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.goldDeep),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              style: const TextStyle(
                color: AppColors.bodyColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppSkeletonList extends StatefulWidget {
  const AppSkeletonList({super.key, this.count = 4, this.itemHeight = 116});

  final int count;
  final double itemHeight;

  @override
  State<AppSkeletonList> createState() => _AppSkeletonListState();
}

class _AppSkeletonListState extends State<AppSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController shimmerController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    shimmerController.dispose();
    super.dispose();
  }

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
      itemCount: widget.count,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => _AppShimmerDealCard(
        height: widget.itemHeight,
        animation: shimmerController,
      ),
    );
  }
}

class AppCategorySkeletonList extends StatefulWidget {
  const AppCategorySkeletonList({super.key, this.count = 5});

  final int count;

  @override
  State<AppCategorySkeletonList> createState() =>
      _AppCategorySkeletonListState();
}

class _AppCategorySkeletonListState extends State<AppCategorySkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController shimmerController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: widget.count,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) => SizedBox(
          width: 104,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.stone),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _AppShimmerBlock(
                  animation: shimmerController,
                  width: 42,
                  height: 42,
                  borderRadius: AppRadius.md,
                ),
                const SizedBox(height: AppSpacing.sm),
                _AppShimmerBlock(
                  animation: shimmerController,
                  width: 70,
                  height: 10,
                ),
                const SizedBox(height: AppSpacing.xs),
                _AppShimmerBlock(
                  animation: shimmerController,
                  width: 48,
                  height: 8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppShimmerDealCard extends StatelessWidget {
  const _AppShimmerDealCard({required this.height, required this.animation});

  final double height;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.stone),
      ),
      child: Row(
        children: [
          _AppShimmerBlock(
            animation: animation,
            width: 58,
            height: 58,
            borderRadius: AppRadius.md,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AppShimmerBlock(animation: animation, width: 150, height: 12),
                const SizedBox(height: AppSpacing.sm),
                _AppShimmerBlock(animation: animation, width: 100, height: 10),
                const Spacer(),
                Row(
                  children: [
                    _AppShimmerBlock(
                      animation: animation,
                      width: 64,
                      height: 18,
                      borderRadius: AppRadius.pill,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: _AppShimmerBlock(
                        animation: animation,
                        height: 8,
                        borderRadius: AppRadius.pill,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppShimmerBlock extends StatelessWidget {
  const _AppShimmerBlock({
    required this.animation,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 6,
  });

  final Animation<double> animation;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final shift = animation.value * 2 - 1;
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(shift - 0.6, 0),
            end: Alignment(shift + 0.6, 0),
            colors: const [
              AppColors.ivory,
              AppColors.surface,
              AppColors.ivory,
            ],
            stops: const [0, 0.5, 1],
          ).createShader(bounds),
          child: child,
        );
      },
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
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
        border: Border(top: BorderSide(color: AppColors.stone)),
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        elevation: 0,
        selectedItemColor: AppColors.emerald,
        unselectedItemColor: AppColors.bodyColor,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        items: const [
          BottomNavigationBarItem(icon: Icon(AppIcons.home), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(AppIcons.explore), label: 'Explore'),
          BottomNavigationBarItem(
              icon: Icon(AppIcons.bookings), label: 'Bookings'),
          BottomNavigationBarItem(
            icon: Icon(AppIcons.notifications),
            label: 'Updates',
          ),
          BottomNavigationBarItem(
              icon: Icon(AppIcons.profile), label: 'Profile'),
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
                      color: AppColors.success,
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
                fontFamily: AppFonts.display,
                fontSize: 24,
                fontWeight: FontWeight.w600,
                fontVariations: <FontVariation>[FontVariation('wght', 600)],
                color: AppColors.headingColor,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.bodyColor,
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
