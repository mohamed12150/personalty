import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/theme.dart';

/// زر المتابعة — حبر مصمت بظل ملوّن، أو إطار هادئ لو كنت تتابع
class FollowButton extends StatelessWidget {
  final bool following;
  final VoidCallback onTap;
  final Color? accent;

  const FollowButton({
    super.key,
    required this.following,
    required this.onTap,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final shadow = accent ?? AppColors.orange;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: following ? Colors.transparent : AppColors.ink,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: following ? AppColors.hairline : AppColors.ink),
          boxShadow: following
              ? null
              : [BoxShadow(color: shadow, offset: const Offset(-3, 3))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              following ? Icons.check : Icons.person_add_alt_1_outlined,
              size: 16,
              color: following ? AppColors.inkMuted : AppColors.paper,
            ),
            const SizedBox(width: 6),
            Text(
              following ? 'تتابعه' : 'متابعة',
              style: AppType.ui(
                size: 13,
                weight: FontWeight.w700,
                color: following ? AppColors.inkMuted : AppColors.paper,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatItem {
  final int value;
  final String label;
  final IconData? icon;
  final Color? iconColor;

  const StatItem(this.value, this.label, {this.icon, this.iconColor});
}

/// شريط أرقام بفواصل شعرية — خواطر / متابِعون / يتابع ...
class StatsStrip extends StatelessWidget {
  final List<StatItem> items;

  const StatsStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) {
        cells.add(Container(width: 1, height: 30, color: AppColors.hairline));
      }
      final item = items[i];
      cells.add(Expanded(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.icon != null) ...[
                  Icon(item.icon, size: 14, color: item.iconColor),
                  const SizedBox(width: 4),
                ],
                Text(
                  arabicDigits(item.value),
                  style: AppType.display(size: 20, weight: FontWeight.w700),
                ),
              ],
            ),
            Text(item.label,
                style: AppType.ui(size: 10.5, color: AppColors.inkSoft)),
          ],
        ),
      ));
    }
    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.hairline)),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: cells),
    );
  }
}
