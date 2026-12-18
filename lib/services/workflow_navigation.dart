import 'package:flutter/material.dart';
import 'avatar_generation_navigation.dart';

/// Keeps the live form route in memory while visiting another bottom tab.
/// Controllers, selections, photos and pending requests remain on that route.
/// Nothing (especially payment fields) is persisted to disk.
class WorkflowNavigation {
  static final _saved = Expando<Route<dynamic>>();
  static const workflowRoutes = {
    '/generateAvatar', '/createClothes', '/clothMeasurement',
    '/personalClothMeasurement', '/measurement', '/avatar',
    '/subscription', '/payment', '/tryOnMethod',
  };

  // FV | Keep the current workflow during tab changes
  static void select(NavigatorState navigator, Route<dynamic>? current,
      String destination) {
    var saved = _saved[navigator];
    if (saved?.isActive != true) saved = null;
    if (current is PageRoute && current.isCurrent &&
        (workflowRoutes.contains(current.settings.name) ||
         current.settings.name == null)) {
      saved = current;
    }
    final avatar = AvatarGenerationNavigation.route;
    if (saved == null && avatar?.navigator == navigator) saved = avatar;
    if (saved != null) {
      _saved[navigator] = saved;
      final retained = saved;
      if (destination == '/home') {
        // FV | Return to the existing screen
        navigator.popUntil((route) => identical(route, retained));
      } else if (current?.settings.name != destination) {
        navigator.pushNamedAndRemoveUntil(
            destination, (route) => identical(route, retained));
      }
      return;
    }
    if (current?.settings.name == destination) return;
    navigator.pushNamedAndRemoveUntil(destination,
        (route) => destination != '/home' && route.settings.name == '/home');
  }
}
