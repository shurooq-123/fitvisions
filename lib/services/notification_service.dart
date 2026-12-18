import 'app_language.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

@pragma('vm:entry-point')
Future<void> backgroundNotification(RemoteMessage message) async {
  await Firebase.initializeApp();
  // Notification payloads are displayed by the OS. History is written by the server.
}

class NotificationService {
  static final navigator = GlobalKey<NavigatorState>();
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static final status = ValueNotifier<String?>(null);
  static String? _registeredUid;
  static String? _deviceToken;
  static OverlayEntry? _banner;
  static Timer? _bannerTimer;

  // FV | Dismiss the banner and cancel its timer
  static void dismissBanner() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    _banner?.remove();
    _banner?.dispose();
    _banner = null;
  }

  // FV | Show a banner at the top
  static void showBanner(String message,
      {String? notificationId, VoidCallback? onTap}) {
    final overlay = navigator.currentState?.overlay;
    if (overlay == null) return;
    dismissBanner();
    _banner = OverlayEntry(
        builder: (context) => Positioned(
              top: 0,
              left: 12,
              right: 12,
              child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          elevation: 5,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                              onTap: () {
                                dismissBanner();
                                if (onTap != null) {
                                  onTap();
                                  return;
                                }
                                navigator.currentState?.pushNamed(
                                    '/notifications',
                                    arguments: notificationId);
                              },
                              child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  child: Row(children: [
                                    Icon(Icons.notifications_outlined,
                                        size: 22,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: Semantics(
                                            liveRegion: true,
                                            child: AppText(message,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium))),
                                    SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: IconButton(
                                            tooltip: MaterialLocalizations.of(
                                                    context)
                                                .closeButtonTooltip,
                                            onPressed: dismissBanner,
                                            icon: const Icon(Icons.close,
                                                size: 18))),
                                  ]))),
                        )),
                  )),
            ));
    overlay.insert(_banner!);
    // FV | Hide the banner after four seconds
    _bannerTimer = Timer(const Duration(seconds: 4), dismissBanner);
  }

  // FV | Listen for incoming notifications
  static Future<void> start() async {
    FirebaseMessaging.onBackgroundMessage(backgroundNotification);
    AppLanguage.locale.addListener(() {
      final token = _deviceToken;
      if (token != null) unawaited(_saveToken(token).catchError((_) {}));
    });
    FirebaseMessaging.onMessage.listen((message) {
      if (FirebaseAuth.instance.currentUser?.uid != message.data['uid']) return;
      showBanner(message.notification?.body ?? 'You have a new notification',
          notificationId: message.data['notificationId'] as String?);
    });
    void open(RemoteMessage message) {
      if (FirebaseAuth.instance.currentUser?.uid == message.data['uid']) {
        navigator.currentState?.pushNamed('/notifications',
            arguments: message.data['notificationId']);
      }
    }

    // FV | Handle a notification tap from the background
    FirebaseMessaging.onMessageOpenedApp.listen(open);
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => open(initial));
    }
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      dismissBanner();
      _deviceToken = null;
      try {
        if (_registeredUid != null && _registeredUid != user?.uid) {
          // Invalidate the device token on account switch, preventing delivery to a former account.
          await FirebaseMessaging.instance.deleteToken();
        }
        _registeredUid = user?.uid;
        if (user != null) await enable();
      } catch (_) {
        status.value =
            'Push connection unavailable. Open Notifications to retry.';
      }
    });
    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      try {
        await _saveToken(token);
      } catch (_) {
        status.value =
            'Could not register this device. Retry in Notifications.';
      }
    });
  }

  // FV | Save the device token for this user
  static Future<void> _saveToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _deviceToken = token;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('devices')
        .doc(token)
        .set({
      'token': token,
      'language': AppLanguage.locale.value.languageCode,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // FV | Request notification permissions
  static Future<void> enable() async {
    try {
      final permission = await FirebaseMessaging.instance.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) {
        status.value =
            'Notifications are disabled. Enable them in your phone settings.';
        return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _saveToken(token);
        status.value = null;
      }
    } catch (_) {
      status.value = 'Could not connect push notifications. Tap Retry.';
    }
  }
}
