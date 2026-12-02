import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants.dart';
import '../../core/supabase_client.dart';
import '../../core/theme.dart';
import '../../models/post.dart';
import '../../providers/economy_provider.dart';
import '../../providers/posts_provider.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/editorial.dart';
import '../../widgets/follow_widgets.dart';
import '../../widgets/user_post_card.dart';

/// صفحة شخصية افتراضية (AI) — معلَنة بوضوح، ولا تُتابَع
class PersonaProfileScreen extends StatefulWidget {
  final int personaId;

  const PersonaProfileScreen({super.key, required this.personaId});

  @override
  State<PersonaProfileScreen> createState() => _PersonaProfileScreenState();
}

class _PersonaProfileScreenState extends State<PersonaProfileScreen> {
  String? _name;
  String? _code;
  String? _bio;
  List<Post> _posts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    context.read<EconomyProvider>().fetchCatalogs();
    final postsProvider = context.read<PostsProvider>();
    try {
      final row = await SupabaseHelper.client
          .from('personas')
          .select()
          .eq('id', widget.personaId)
          .single();
      final posts = await postsProvider.fetchPersonaPosts(widget.personaId);
      if (mounted) {
        setState(() {
          _name = row['name_ar'];
          _code = row['code'];
          _bio = row['bio'];
          _posts = posts;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading persona: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.ink),
          ),
        ),
      );
    }

    if (_name == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('لم نجد هذه الشخصية.', style: AppType.display(size: 20)),
              const SizedBox(height: 16),
              GhostButton(label: 'عودة', onTap: () => context.pop()),
            ],
          ),
        ),
      );
    }

    final economy = context.watch<EconomyProvider>();
    final accent = AppColors.accentForCode(_code);
    final avatarId = _posts.isNotEmpty ? _posts.first.authorAvatarId : null;
    final avatarPath = economy.avatarPath(avatarId);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => context.pop(),
                  icon: Icon(Icons.arrow_back, size: 20, color: AppColors.ink),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (avatarPath != null)
                  AvatarView(
                    assetPath: avatarPath,
                    personality: _code,
                    size: 150,
                    fullBody: true,
                  )
                else
                  AvatarView(
                    personality: _code,
                    fallbackText: typeEmoji(_code),
                    size: 84,
                  ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_name!,
                          style: AppType.display(size: 26, height: 1.3)),
                      const SizedBox(height: 4),
                      if (_code != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_code!,
                                style: AppType.mono(size: 16, letterSpacing: 4)),
                            Container(height: 4, width: 64, color: accent),
                          ],
                        ),
                      const SizedBox(height: 10),
                      // إفصاح واضح أنها شخصية ذكاء اصطناعي
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.inkSoft),
                        ),
                        child: Text(
                          'شخصية افتراضية · AI',
                          style: AppType.mono(
                              size: 10.5, color: AppColors.inkMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_bio != null && _bio!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(_bio!,
                  style: AppType.ui(
                      size: 13, height: 1.9, color: AppColors.inkMuted)),
            ],
            const SizedBox(height: 18),
            StatsStrip(items: [StatItem(_posts.length, 'خاطرة')]),
            const SizedBox(height: 24),
            SectionHead(number: '01', title: 'خواطر', accent: accent),
            const SizedBox(height: 12),
            if (_posts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Center(
                  child: Text('لا خواطر منشورة بعد.',
                      style: AppType.ui(size: 12.5, color: AppColors.inkSoft)),
                ),
              )
            else
              for (final post in _posts) ...[
                UserPostCard(post: post),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}
