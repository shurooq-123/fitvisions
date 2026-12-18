import 'package:flutter/material.dart';

class RouteVisibility extends NavigatorObserver {
  static PageRoute<dynamic>? activePage;
  static final currentRoute = ValueNotifier<String?>(null);
  static final tabIndex = ValueNotifier<int>(0);
  static final publicPage = ValueNotifier<bool>(true);
  static const publicRoutes = {
    '/',
    '/login',
    '/register',
    '/forgot',
    '/adminLogin',
    '/adminForgot'
  };
  // FV | Update the active tab and navigation visibility
  void update(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    activePage = route;
    final hidden = publicRoutes.contains(route.settings.name);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      currentRoute.value = route.settings.name;
      publicPage.value = hidden;
      final tab = ['/home', '/profile', '/history', '/helpSupport']
          .indexOf(route.settings.name ?? '');
      if (tab >= 0) {
        tabIndex.value = tab;
      } else if (route.settings.name == null || const {
        '/generateAvatar', '/createClothes', '/clothMeasurement',
        '/personalClothMeasurement', '/measurement', '/avatar',
        '/subscription', '/payment', '/tryOnMethod',
      }.contains(route.settings.name)) {
        tabIndex.value = 0;
      }
    });
  }

  @override
  void didPush(Route route, Route? previousRoute) => update(route);
  @override
  void didPop(Route route, Route? previousRoute) => update(previousRoute);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => update(newRoute);
}
