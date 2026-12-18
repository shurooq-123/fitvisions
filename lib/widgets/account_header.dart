import '../services/app_language.dart';
import '../services/route_visibility.dart';
import '../constants/app_colors.dart';
import '../services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AccountHeader extends StatelessWidget {
  const AccountHeader({super.key});
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    if (Firebase.apps.isEmpty) return const SizedBox.shrink();
    return ValueListenableBuilder<String?>(
        valueListenable: RouteVisibility.currentRoute,
        builder: (context, route, _) =>
            // FV | Hide account controls on public screens
            RouteVisibility.publicRoutes.contains(route)
                ? const SizedBox.shrink()
                : _signedInHeader(context));
  }

  Widget _signedInHeader(BuildContext context) {
    return StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, auth) {
          final user = auth.data;
          if (user == null) return const SizedBox.shrink();
          return Material(
              color: AppColors.page(context, const Color(0xFFFAF0F3)),
              child: SafeArea(
                  bottom: false,
                  child: Row(children: [
                    if (RouteVisibility.currentRoute.value != '/home')
                      IconButton(
                        key: const ValueKey('fixed-account-back'),
                        tooltip:
                            MaterialLocalizations.of(context).backButtonTooltip,
                        icon: const BackButtonIcon(),
                        onPressed: () {
                          final navigator =
                              NotificationService.navigator.currentState;
                          if (navigator == null) return;
                          if (navigator.canPop()) {
                            navigator.pop();
                          } else {
                            // Explicit button exit only: root swipe/back is blocked.
                            SystemNavigator.pop();
                          }
                        },
                      ),
                    Expanded(
                        child: StreamBuilder<
                                DocumentSnapshot<Map<String, dynamic>>>(
                            stream: FirebaseFirestore.instance
                                .collection('users')
                                .doc(user.uid)
                                .snapshots(),
                            builder: (_, snapshot) {
                              final d = snapshot.data?.data();
                              final name =
                                  '${d?['firstName'] ?? ''} ${d?['lastName'] ?? ''}'
                                      .trim();
                              return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: AccountName(name.isEmpty
                                      ? (user.displayName ?? 'FitVisions')
                                      : name));
                            })),
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(user.uid)
                            .snapshots(),
                        builder: (_, profile) => profile.data
                                    ?.data()?['role'] !=
                                'user'
                            ? const SizedBox.shrink()
                            : StreamBuilder<
                                    QuerySnapshot<Map<String, dynamic>>>(
                                stream: FirebaseFirestore.instance
                                    .collection('notifications')
                                    .where('uid', isEqualTo: user.uid)
                                    .snapshots(),
                                builder: (_, snapshot) {
                                  final count = snapshot.data?.docs
                                          .where(
                                              // FV | Count unread notifications
                                              (d) => d.data()['read'] != true)
                                          .length ??
                                      0;
                                  return IconButton(
                                      tooltip:
                                          tr('Notifications ($count unread)'),
                                      onPressed: () => NotificationService
                                          .navigator.currentState!
                                          .pushNamed('/notifications'),
                                      icon: Badge(
                                          isLabelVisible: count > 0,
                                          label: AppText('$count'),
                                          child: const Icon(
                                              Icons.notifications_outlined)));
                                })),
                  ])));
        });
  }
}

/// Keep user-entered names literal in both languages, with the full name
/// available to accessibility services even if the visible text is truncated.
class AccountName extends StatelessWidget {
  const AccountName(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) => Semantics(
        label: name,
        excludeSemantics: true,
        child: Tooltip(
            message: name,
            child: Text(name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontFamily: 'TimesNewRoman',
                    fontSize: 17,
                    fontWeight: FontWeight.normal))),
      );
}
