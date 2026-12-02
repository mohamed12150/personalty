import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../core/supabase_client.dart';
import '../core/theme.dart';
import '../models/profile.dart';
import '../providers/profile_provider.dart';
import 'editorial.dart';

/// تكلفة حماية السلسلة — يجب أن تطابق protect_streak() في قاعدة البيانات
const int kStreakProtectCost = 20;

enum _BoxState { guest, openedToday, continuing, atRisk, fresh }

/// حالة الصندوق — اليوم محسوب بتوقيت UTC مثل السيرفر
class _BoxStatus {
  final _BoxState state;
  final int streak; // السلسلة المعروضة الآن

  const _BoxStatus(this.state, this.streak);

  factory _BoxStatus.of(Profile? p) {
    if (p == null) return const _BoxStatus(_BoxState.guest, 0);
    final last = p.lastBoxDate;
    if (last == null) return const _BoxStatus(_BoxState.fresh, 0);
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final lastDay = DateTime.utc(last.year, last.month, last.day);
    final days = today.difference(lastDay).inDays;
    if (days <= 0) return _BoxStatus(_BoxState.openedToday, p.dailyStreak);
    if (days == 1) return _BoxStatus(_BoxState.continuing, p.dailyStreak);
    if (days == 2 && p.dailyStreak >= 2) {
      return _BoxStatus(_BoxState.atRisk, p.dailyStreak);
    }
    return const _BoxStatus(_BoxState.fresh, 0);
  }

  /// كم مربعاً ممتلئاً من أيام الأسبوع السبعة
  int get weekFilled {
    if (streak == 0) return 0;
    if (state == _BoxState.openedToday) return ((streak - 1) % 7) + 1;
    return streak % 7;
  }
}

/// كتلة الصفحة الرئيسية: السلسلة اليومية + صندوق اليوم
class DailyBoxBlock extends StatelessWidget {
  const DailyBoxBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>().profile;
    final status = _BoxStatus.of(profile);

    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.hairline)),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '🔥',
                style: TextStyle(
                  fontSize: 26,
                  color: status.streak > 0 ? null : AppColors.inkSoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.streak > 0
                          ? 'سلسلتك: ${arabicDigits(status.streak)} ${status.streak == 1 ? 'يوم' : 'أيام'}'
                          : 'صندوق اليوم',
                      style: AppType.display(size: 17, height: 1.3),
                    ),
                    Text(
                      _subtitle(status),
                      style: AppType.ui(
                        size: 11.5,
                        color: status.state == _BoxState.atRisk
                            ? AppColors.orange
                            : AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _action(context, status),
            ],
          ),
          if (status.state != _BoxState.guest) ...[
            const SizedBox(height: 12),
            _WeekStrip(filled: status.weekFilled),
          ],
          if (status.state == _BoxState.atRisk) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkButton(
                    label: 'احمِها بـ${arabicDigits(kStreakProtectCost)} ورقة',
                    shadowColor: AppColors.orange,
                    expanded: true,
                    onTap: () => _protect(context),
                  ),
                ),
                const SizedBox(width: 10),
                GhostButton(
                  label: 'ابدأ من جديد',
                  onTap: () => _open(context),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _subtitle(_BoxStatus s) => switch (s.state) {
        _BoxState.guest => 'سجّل الدخول وافتح صندوقاً كل يوم 🍃',
        _BoxState.openedToday => 'فتحت صندوق اليوم — عُد غداً لتكمل',
        _BoxState.continuing => 'صندوقك جاهز — افتحه لتكمل السلسلة',
        _BoxState.atRisk =>
          'فاتك يوم! سلسلة ${arabicDigits(s.streak)} أيام على وشك الضياع',
        _BoxState.fresh => 'افتح صندوقاً كل يوم — واليوم السابع مكافأة كبرى',
      };

  Widget _action(BuildContext context, _BoxStatus s) {
    switch (s.state) {
      case _BoxState.guest:
        return InkButton(
          label: 'دخول',
          shadowColor: AppColors.green,
          onTap: () => context.push('/auth'),
        );
      case _BoxState.openedToday:
        return Icon(Icons.check, size: 22, color: AppColors.green);
      case _BoxState.atRisk:
        return const SizedBox.shrink();
      case _BoxState.continuing:
      case _BoxState.fresh:
        return InkButton(
          label: 'افتح',
          shadowColor: AppColors.green,
          onTap: () => _open(context),
        );
    }
  }

  Future<void> _open(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _OpenBoxDialog(),
    );
    if (context.mounted) await context.read<ProfileProvider>().refresh();
  }

  Future<void> _protect(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final profileProvider = context.read<ProfileProvider>();
    try {
      final res = await SupabaseHelper.client.rpc('protect_streak');
      final data = Map<String, dynamic>.from(res as Map);
      if (data['ok'] == true) {
        HapticFeedback.mediumImpact();
        await profileProvider.refresh();
        if (context.mounted) await _open(context);
        return;
      }
      messenger.showSnackBar(SnackBar(
        content: Text(data['error'] == 'insufficient'
            ? 'رصيدك لا يكفي — تحتاج ${arabicDigits(kStreakProtectCost)} ورقة'
            : 'لم يعد بالإمكان حماية هذه السلسلة'),
      ));
      await profileProvider.refresh();
    } catch (e) {
      debugPrint('protect_streak error: $e');
      messenger.showSnackBar(
          const SnackBar(content: Text('تعذّر الاتصال — حاول مجدداً')));
    }
  }
}

/// سبعة مربعات للأسبوع — السابع يحمل مكافأة الأسبوع
class _WeekStrip extends StatelessWidget {
  final int filled;

  const _WeekStrip({required this.filled});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: Container(
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: i < filled ? AppColors.green : Colors.transparent,
                border: Border.all(
                  color: i < filled
                      ? AppColors.green
                      : (i == 6 ? AppColors.orange : AppColors.hairline),
                ),
              ),
              child: i == 6
                  ? Text(
                      '+${arabicDigits(50)}',
                      style: AppType.mono(
                        size: 9.5,
                        color: i < filled
                            ? AppColors.onColor(AppColors.green)
                            : AppColors.orange,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ],
    );
  }
}

/// نافذة فتح الصندوق: يهتز ثم يكشف المكافأة
class _OpenBoxDialog extends StatefulWidget {
  const _OpenBoxDialog();

  @override
  State<_OpenBoxDialog> createState() => _OpenBoxDialogState();
}

class _OpenBoxDialogState extends State<_OpenBoxDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
  )..repeat(reverse: true);

  Map<String, dynamic>? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final started = DateTime.now();
    Map<String, dynamic>? result;
    String? error;
    try {
      final res = await SupabaseHelper.client.rpc('open_daily_box');
      final data = Map<String, dynamic>.from(res as Map);
      if (data['ok'] == true) {
        result = data;
      } else {
        error = data['error'] == 'already_opened'
            ? 'فتحت صندوق اليوم بالفعل — عُد غداً'
            : 'سجّل الدخول أولاً';
      }
    } catch (e) {
      debugPrint('open_daily_box error: $e');
      error = 'تعذّر الاتصال — حاول مجدداً';
    }
    // تشويق قصير حتى لو ردّ السيرفر بسرعة
    final wait = const Duration(milliseconds: 1300) -
        DateTime.now().difference(started);
    if (wait > Duration.zero) await Future.delayed(wait);
    if (!mounted) return;
    _shake.stop();
    if (result != null) HapticFeedback.heavyImpact();
    setState(() {
      _result = result;
      _error = error;
    });
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = _result != null || _error != null;
    return Dialog(
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: AppColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween(begin: 0.9, end: 1.0).animate(anim),
              child: child,
            ),
          ),
          child: !done
              ? _buildShaking()
              : (_result != null ? _buildReveal(_result!) : _buildError()),
        ),
      ),
    );
  }

  Widget _buildShaking() {
    return Column(
      key: const ValueKey('shake'),
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.rotate(
            angle: (_shake.value - 0.5) * 0.16,
            child: child,
          ),
          child: const _BoxArt(),
        ),
        const SizedBox(height: 18),
        Text('يُفتح الصندوق…',
            style: AppType.ui(size: 13, color: AppColors.inkMuted)),
      ],
    );
  }

  Widget _buildReveal(Map<String, dynamic> r) {
    final reward = (r['reward'] as num).toInt();
    final bonus = (r['bonus'] as num?)?.toInt() ?? 0;
    final streak = (r['streak'] as num).toInt();
    final rarity = r['rarity'] as String?;

    return Column(
      key: const ValueKey('reveal'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (rarity == 'rare')
          StampBadge(text: 'نادرة!', color: AppColors.orange)
        else if (rarity == 'good')
          StampBadge(text: 'حظ جيد', color: AppColors.blue),
        if (rarity != 'common') const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.eco, size: 30, color: AppColors.green),
            const SizedBox(width: 6),
            Text(
              '+${arabicDigits(reward)}',
              style: AppType.display(
                  size: 54, weight: FontWeight.w700, height: 1.1),
            ),
          ],
        ),
        Text('ورقة في محفظتك',
            style: AppType.ui(size: 13, color: AppColors.inkMuted)),
        if (bonus > 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.orange),
            ),
            child: Text(
              '+${arabicDigits(bonus)} مكافأة الأسبوع الكامل 🔥',
              style: AppType.ui(
                  size: 13, weight: FontWeight.w700, color: AppColors.orange),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const Hairline(),
        const SizedBox(height: 12),
        Text(
          '🔥 سلسلتك الآن ${arabicDigits(streak)} ${streak == 1 ? 'يوم' : 'أيام'}',
          style: AppType.display(size: 17),
        ),
        const SizedBox(height: 4),
        Text(
          bonus > 0
              ? 'أسبوع جديد يبدأ غداً'
              : 'باقي ${arabicDigits(7 - streak % 7)} على مكافأة الأسبوع',
          style: AppType.ui(size: 11.5, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 20),
        InkButton(
          label: 'رائع',
          shadowColor: AppColors.green,
          expanded: true,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Column(
      key: const ValueKey('error'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_error!,
            textAlign: TextAlign.center,
            style: AppType.ui(size: 14, height: 1.8)),
        const SizedBox(height: 18),
        GhostButton(
          label: 'حسناً',
          expanded: true,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// رسم الصندوق: مربع بحبر وغطاء وشريط أخضر وظل مُزاح
class _BoxArt extends StatelessWidget {
  const _BoxArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 104,
            height: 96,
            margin: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              color: AppColors.paper,
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: [
                BoxShadow(color: AppColors.green, offset: const Offset(-5, 5)),
              ],
            ),
          ),
          // الغطاء
          Positioned(
            top: 6,
            child: Container(
              width: 116,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.paper,
                border: Border.all(color: AppColors.ink, width: 2),
              ),
            ),
          ),
          // الشريط العمودي
          Positioned(
            top: 6,
            bottom: 8,
            child: Container(width: 14, color: AppColors.green),
          ),
        ],
      ),
    );
  }
}
