import 'ai_assistance_screen.dart';
import '../services/app_language.dart';
import '../widgets/language_selector.dart';
import '../widgets/subscription_summary.dart';
import '../widgets/prototype_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/appearance_switch.dart';
import '../constants/app_colors.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final user = FirebaseAuth.instance.currentUser;
    return PrototypePage(
        title: 'Profile',
        index: 1,
        child: Column(children: [
          user == null
              ? const AppText('No user logged in')
              : FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .doc(user.uid)
                      .get(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const AppText(
                          'Could not load profile. Please try again.');
                    }
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const CircularProgressIndicator();
                    }
                    final data =
                        snapshot.data?.data() as Map<String, dynamic>? ?? {};
                    final name =
                        '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'
                            .trim();
                    return Column(children: [
                      PrototypePanel(
                          radius: 30,
                          padding: 12,
                          child: Column(children: [
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Column(children: [
                                  Icon(Icons.account_circle,
                                      size: 65,
                                      color: AppColors.accent(context)),
                                  const SizedBox(height: 12),
                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Text(name.isEmpty ? 'User' : name,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                                fontSize: 21,
                                                fontWeight: FontWeight.normal)),
                                        const SizedBox(height: 5),
                                        Text(
                                            textDirection: TextDirection.ltr,
                                            data['email'] ?? user.email ?? '',
                                            style:
                                                const TextStyle(fontSize: 15)),
                                        if ((data['phone'] ?? '')
                                            .toString()
                                            .isNotEmpty)
                                          Text(
                                              textDirection: TextDirection.ltr,
                                              '${data['phone']}'.startsWith('+')
                                                  ? '${data['phone']}'
                                                  : '+968 ${data['phone']}',
                                              style: const TextStyle(
                                                  fontSize: 15)),
                                      ])
                                ])),
                            group(context, [
                              menu(context, Icons.history, 'My History',
                                  '/history'),
                              menu(context, Icons.workspace_premium,
                                  'Subscription', '/subscription'),
                              menu(
                                  context, Icons.payment, 'Payment', '/payment',
                                  onTap: () => showSubscriptionDetails(context,
                                      showPayment: true)),
                            ]),
                            const SizedBox(height: 12),
                            group(context, [
                              menu(context, Icons.lock_outline,
                                  'Change Password', '/changePassword'),
                              menu(context, Icons.help_outline,
                                  'Help & support', '/helpSupport'),
                              menu(context, Icons.auto_awesome,
                                  'Recommended For You', '/recommendations',
                                  onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const AiAssistanceScreen(
                                                  recommendations: true)))),
                              menu(context, Icons.picture_as_pdf_outlined,
                                  'Reports', '/reports'),
                              // FV | Show language and theme settings
                              const AppearanceSwitch(),
                              const LanguageSelector(),
                              menu(context, Icons.info_outline, 'About Us',
                                  '/about'),
                            ]),
                          ])),
                      const SizedBox(height: 25),
                      PrototypeButton('Logout', onPressed: () async {
                        await AuthService.logout();
                        if (!context.mounted) return;
                        Navigator.pushNamedAndRemoveUntil(
                            context, '/', (_) => false);
                      }),
                    ]);
                  }),
        ]));
  }

  Widget group(BuildContext context, List<Widget> children) => Container(
      decoration: BoxDecoration(
          color: AppColors.field(context),
          border: Border.all(
              color: AppColors.adaptive(
                  context, const Color(0xFFEAD7DF), const Color(0xFF624554))),
          borderRadius: BorderRadius.circular(20)),
      child: Column(children: children));
  // FV | Open subscription details
  Future<void> showSubscriptionDetails(BuildContext context,
      {bool showPayment = false}) {
    return showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: AppText(showPayment ? 'Payment details' : 'Subscription'),
              scrollable: true,
              content: SubscriptionSummary(
                showPayment: showPayment,
                onChoosePlan: () {
                  Navigator.pop(dialogContext);
                  Navigator.pushNamed(context, '/subscription');
                },
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const AppText('Close')),
              ],
            ));
  }

  Widget menu(BuildContext context, IconData icon, String text, String route,
          {VoidCallback? onTap}) =>
      ListTile(
          dense: true,
          leading: Icon(icon, color: AppColors.accent(context), size: 23),
          title: AppText(text, style: const TextStyle(fontSize: 16)),
          trailing:
              const Icon(Icons.chevron_right, color: Colors.grey, size: 22),
          onTap: onTap ?? () => Navigator.pushNamed(context, route));
}
