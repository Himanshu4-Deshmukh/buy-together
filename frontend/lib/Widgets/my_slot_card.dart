import 'package:flutter/material.dart';

import '../Screens/bookings_screen.dart';
import '../app_colors.dart';

class JoinedBadge extends StatelessWidget {
  const JoinedBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xffE7F2E8),
          borderRadius: BorderRadius.circular(5),
        ),
        child: const Text('Joined',
            style: TextStyle(
                fontSize: 9,
                color: AppColors.primaryGreenColor,
                fontWeight: FontWeight.w800)),
      );
}

String formatMySlotTimeLeft(DateTime? deadline, DateTime now) {
  if (deadline == null) return 'Time unavailable';
  final remaining = deadline.difference(now);
  if (remaining <= Duration.zero) return 'Ending soon';
  final days = remaining.inDays;
  final hours = remaining.inHours % 24;
  if (days > 0) return '${days}d ${hours}h left';
  final minutes = remaining.inMinutes % 60;
  if (remaining.inHours > 0) return '${remaining.inHours}h ${minutes}m left';
  return '${remaining.inMinutes.clamp(1, 59)}m left';
}

void openMySlot(BuildContext context, Map<String, dynamic> slot) {
  final status = slot['status']?.toString();
  final id = slot['id']?.toString() ?? slot['_id']?.toString() ?? '';
  if (status == 'CLOSED' && slot['myBookingId'] != null) {
    final route = BookingsScreen.routeForCategoryName(
          slot['categoryName']?.toString(),
        ) ??
        '/bookings';
    Navigator.pushNamed(context, route,
        arguments: slot['myBookingId'].toString());
    return;
  }
  Navigator.pushNamed(context, '/slots/detail', arguments: id);
}

class MySlotCard extends StatelessWidget {
  const MySlotCard({
    super.key,
    required this.slot,
    required this.now,
    required this.onTap,
    this.horizontal = false,
    this.cardWidth,
    this.cardHeight,
    this.compact = false,
  });

  final Map<String, dynamic> slot;
  final DateTime now;
  final VoidCallback onTap;
  final bool horizontal;
  final double? cardWidth;
  final double? cardHeight;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final status = slot['status']?.toString() ?? 'OPEN';
    final cancelled = status == 'CANCELLED';
    final foreground =
        cancelled ? const Color(0xff59635B) : const Color(0xff202820);
    final secondary =
        cancelled ? const Color(0xff737B75) : const Color(0xff68736B);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          slot['productName']?.toString() ?? 'Group slot',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: compact ? 13 : 14,
            color: foreground,
          ),
        ),
        SizedBox(height: compact ? 1 : 2),
        Text(
          slot['city']?.toString() ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: compact ? 11 : 12, color: secondary),
        ),
        SizedBox(height: compact ? 4 : 9),
        if (status == 'OPEN') ...[
          Text(
            '${((slot['currentDiscountPercent'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}% today',
            style: TextStyle(
              color: AppColors.primaryGreenColor,
              fontWeight: FontWeight.w800,
              fontSize: compact ? 12 : 13,
            ),
          ),
          Text(
            formatMySlotTimeLeft(
              DateTime.tryParse(slot['deadline']?.toString() ?? ''),
              now,
            ),
            style: TextStyle(fontSize: compact ? 11 : 12, color: secondary),
          ),
        ] else if (status == 'CLOSED') ...[
          Text('Buying period ended',
              style: TextStyle(color: foreground, fontWeight: FontWeight.w700)),
          Text('Final discount in My Bookings',
              style: TextStyle(fontSize: compact ? 11 : 12, color: secondary)),
        ] else ...[
          Text('Cancelled',
              style: TextStyle(color: foreground, fontWeight: FontWeight.w700)),
          if (slot['cancelReason']?.toString().trim().isNotEmpty == true)
            Text(
              slot['cancelReason'].toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: compact ? 11 : 12, color: secondary),
            ),
        ],
      ],
    );
    final cardContent = compact && cardHeight != null
        ? FittedBox(
            alignment: Alignment.topLeft,
            fit: BoxFit.scaleDown,
            child: content,
          )
        : content;

    return SizedBox(
      width: cardWidth ?? (horizontal ? 226 : double.infinity),
      height: cardHeight,
      child: Card(
        margin: EdgeInsets.zero,
        color: cancelled ? const Color(0xffECEEEC) : Colors.white,
        elevation: 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(compact ? 7 : 13),
            child: cardContent,
          ),
        ),
      ),
    );
  }
}
