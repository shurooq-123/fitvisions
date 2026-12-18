import 'package:flutter/material.dart';

/// Retains the live avatar route during bottom-tab navigation, including its
/// pending request, result and history-save operation. Cleared on disposal.
class AvatarGenerationNavigation {
  static Route<dynamic>? _route;
  static Route<dynamic>? get route => _route?.isActive == true ? _route : null;

  // FV | Keep the active generation screen
  static void retain(Route<dynamic>? route) => _route = route;
  static void release(Route<dynamic>? route) {
    if (identical(_route, route)) _route = null;
  }

  static bool keep(Route<dynamic> candidate) => identical(candidate, route);

  // FV | Return to the pending avatar
  static bool resume(BuildContext context) {
    final saved = route;
    if (saved == null || saved.navigator != Navigator.of(context)) return false;
    Navigator.of(context).popUntil((candidate) => identical(candidate, saved));
    return true;
  }
}
