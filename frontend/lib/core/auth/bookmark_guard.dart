import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../utils/ui_feedback.dart';
import '../../screens/login_screen.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';

/// Helper to toggle bookmarks cleanly for guests and authenticated users.
class BookmarkGuard {
  static void toggle(
    BuildContext context,
    String itemId, {
    String itemName = 'item',
  }) {
    final state = context.read<AppState>();
    if (!state.permissions.canBookmark) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(state.tr('msg_sign_in_required_bookmarks')),
          backgroundColor: const Color(0xFF1F2937),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          action: SnackBarAction(
            label: state.tr('prof_sign_in'),
            textColor: AppColors.orange,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    state.toggleBookmark(itemId);
    CamsoFeedback.showInfo(
      context,
      state.isBookmarked(itemId)
          ? state.tr('bm_added')
          : state.tr('bm_removed'),
      duration: const Duration(milliseconds: 1200),
    );
  }
}
