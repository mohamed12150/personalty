import 'package:flutter/material.dart';
import '../core/supabase_client.dart';

/// من أتابعهم — مستخدمون حقيقيون فقط (الشخصيات الافتراضية لا تُتابَع)
class FollowProvider extends ChangeNotifier {
  Set<String> _users = {};
  bool _loaded = false;

  Set<String> get followingUsers => _users;

  bool followsUser(String id) => _users.contains(id);

  Future<void> load({bool force = false}) async {
    final user = SupabaseHelper.client.auth.currentUser;
    if (user == null || (_loaded && !force)) return;
    try {
      final res = await SupabaseHelper.client
          .from('follows')
          .select('followee_id')
          .eq('follower_id', user.id);
      _users = (res as List).map((r) => r['followee_id'] as String).toSet();
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading follows: $e');
    }
  }

  /// متابعة/إلغاء مستخدم — يرجع false لو غير مسجل
  Future<bool> toggleUser(String id) async {
    final me = SupabaseHelper.client.auth.currentUser;
    if (me == null) return false;

    final wasFollowing = followsUser(id);
    void apply(bool follow) {
      follow ? _users.add(id) : _users.remove(id);
      notifyListeners();
    }

    apply(!wasFollowing); // تحديث متفائل
    try {
      if (wasFollowing) {
        await SupabaseHelper.client
            .from('follows')
            .delete()
            .eq('follower_id', me.id)
            .eq('followee_id', id);
      } else {
        await SupabaseHelper.client
            .from('follows')
            .insert({'follower_id': me.id, 'followee_id': id});
      }
    } catch (e) {
      debugPrint('Error toggling follow: $e');
      apply(wasFollowing); // تراجع
    }
    return true;
  }

  void clear() {
    _users = {};
    _loaded = false;
    notifyListeners();
  }
}
