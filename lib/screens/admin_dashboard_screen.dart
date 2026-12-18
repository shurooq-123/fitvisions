import '../constants/app_theme.dart';
import 'admin_activity_screen.dart';
import '../services/app_data_service.dart';
import 'revenue_screen.dart';
import '../widgets/fashion_backdrop.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/appearance.dart';
import 'admin_users_screen.dart';

enum _AdminSetting { lightMode, darkMode, arabic, english, changePassword }

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.firestore});

  final FirebaseFirestore? firestore;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const bg = Color(0xFFFAF0F3);
  static const brown = Color(0xFF85465F);
  static const purple = Color(0xFF914C6A);
  static const panel = Color(0xFFFFFAF8);

  late final db = widget.firestore ?? FirebaseFirestore.instance;
  late final users = db.collection('users').snapshots();
  late final payments = db.collection('payments').snapshots();

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Scaffold(
            backgroundColor: AppColors.page(context, bg),
            bottomNavigationBar: adminBottomNav(context, 0),
            body: FashionBackdrop(
                child: SafeArea(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _dashboardHeader(context)),
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // FV | Show the user count
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: users,
                          builder: (context, snapshot) => _statBox(
                            Icons.groups,
                            'Total Users',
                            snapshot.data?.docs
                                    .where(
                                        (doc) => doc.data()['archived'] != true)
                                    .length
                                    .toString() ??
                                (snapshot.hasError ? 'Unavailable' : '…'),
                            onTap: () => Navigator.push(
                              context,
                              accountRoute(
                                builder: (_) => AdminUsersScreen(firestore: db),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: payments,
                          builder: (context, snapshot) {
                            final total =
                                snapshot.data?.docs.fold<num>(0, (sum, doc) {
                              final data = doc.data();
                              return const ['pending', 'demo_active', 'paid']
                                          .contains(data['status']) &&
                                      data['amount'] is num
                                  ? sum + (data['amount'] as num)
                                  : sum;
                            });
                            return Column(children: [
                              // FV | Show demo revenue
                              _statBox(
                                  Icons.stacked_line_chart,
                                  'Demo Revenue',
                                  total == null
                                      ? (snapshot.hasError
                                          ? 'Unavailable'
                                          : '…')
                                      : '${total.toStringAsFixed(total * 100 == (total * 100).round() ? 2 : 3)} ${tr("OMR")}',
                                  onTap: () => Navigator.push(
                                      context,
                                      accountRoute(
                                          builder: (_) => RevenueScreen(db)))),
                              if (snapshot.hasData &&
                                  total != null &&
                                  total > 0)
                                _monthlyChart(snapshot.data!.docs),
                            ]);
                          },
                        ),
                        const SizedBox(height: 10),
                        _managementButtons(context),
                      ],
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const SizedBox(height: 18),
                        _logoutButton(context),
                      ],
                    ),
                  ),
                ],
              ),
            )),
          ));

  // FV | Group admin shortcuts
  Widget _dashboardHeader(BuildContext context) => Column(
        children: [
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
                icon: Icon(Icons.arrow_back_ios,
                    size: 32, color: AppColors.ink(context)),
              ),
              const Spacer(),
              if (widget.firestore == null && AppDataService.uid != null)
                AdminFeedbackBell(db, AppDataService.uid!),
              IconButton(
                  tooltip: tr('Download and share reports'),
                  icon: const Icon(Icons.description_outlined),
                  onPressed: () => Navigator.pushNamed(context, '/reports')),
              PopupMenuButton<_AdminSetting>(
                tooltip: tr('Account settings'),
                onSelected: (setting) async {
                  switch (setting) {
                    case _AdminSetting.lightMode:
                      await Appearance.setDark(false);
                    case _AdminSetting.darkMode:
                      await Appearance.setDark(true);
                    case _AdminSetting.arabic:
                      await AppLanguage.set('ar');
                    case _AdminSetting.english:
                      await AppLanguage.set('en');
                    case _AdminSetting.changePassword:
                      await Navigator.pushNamed(context, '/changePassword');
                  }
                },
                itemBuilder: (context) {
                  final dark = Theme.of(context).brightness == Brightness.dark;
                  return [
                    CheckedPopupMenuItem(
                        value: _AdminSetting.lightMode,
                        checked: !dark,
                        child: const Row(children: [
                          Icon(Icons.light_mode_outlined),
                          SizedBox(width: 8),
                          AppText('Light mode')
                        ])),
                    CheckedPopupMenuItem(
                        value: _AdminSetting.darkMode,
                        checked: dark,
                        child: const Row(children: [
                          Icon(Icons.dark_mode_outlined),
                          SizedBox(width: 8),
                          AppText('Dark mode')
                        ])),
                    CheckedPopupMenuItem(
                        value: _AdminSetting.arabic,
                        checked: AppLanguage.locale.value.languageCode == 'ar',
                        child: const Row(children: [
                          Icon(Icons.translate),
                          SizedBox(width: 8),
                          Text('العربية')
                        ])),
                    CheckedPopupMenuItem(
                        value: _AdminSetting.english,
                        checked: AppLanguage.locale.value.languageCode == 'en',
                        child: const Row(children: [
                          Icon(Icons.translate),
                          SizedBox(width: 8),
                          Text('English')
                        ])),
                    const PopupMenuItem(
                        value: _AdminSetting.changePassword,
                        child: AppText('Change password')),
                  ];
                },
              ),
            ],
          ),
          TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                      offset: Offset(0, 18 * (1 - v)), child: child)),
              child: Container(
                  width: MediaQuery.sizeOf(context)
                          .width
                          .clamp(0, 440)
                          .toDouble() *
                      .90,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(
                          colors: [Color(0xff542239), Color(0xff904b69)])),
                  child: const Row(children: [
                    Icon(Icons.insights_rounded, color: Colors.white, size: 34),
                    SizedBox(width: 14),
                    Expanded(
                        child: AppText('Admin Dashboard',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.normal,
                                fontSize: 24)))
                  ]))),
          const SizedBox(height: 22),
        ],
      );

  // FV | Plot monthly totals
  Widget _monthlyChart(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> payments) {
    final now = omanDate(Timestamp.now())!;
    final months =
        List.generate(6, (i) => DateTime(now.year, now.month - 5 + i));
    final totals = List<double>.filled(6, 0);
    for (final payment in payments) {
      final data = payment.data();
      final date = omanDate(data['createdAt']);
      if (date == null ||
          data['amount'] is! num ||
          !const ['pending', 'paid', 'demo_active'].contains(data['status']))
        continue;
      final index = months.indexOf(DateTime(date.year, date.month));
      if (index >= 0) totals[index] += (data['amount'] as num).toDouble();
    }
    final peak = totals.reduce((a, b) => a > b ? a : b);
    if (peak <= 0) return const SizedBox.shrink();
    return Container(
        width: MediaQuery.sizeOf(context).width.clamp(0, 440).toDouble() * .90,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(top: 10),
        decoration: BoxDecoration(
            color: AppColors.panel(context, panel),
            borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          const AppText('Last six months • OMR',
              style: TextStyle(fontWeight: FontWeight.normal)),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (int i = 0; i < 6; i++)
              Expanded(
                  child: Tooltip(
                      message:
                          '${MaterialLocalizations.of(context).formatMonthYear(months[i])} • ${totals[i].toStringAsFixed(3)} ${tr("OMR")}',
                      child: Column(children: [
                        FittedBox(
                            child: Text(totals[i].toStringAsFixed(2),
                                style: const TextStyle(fontSize: 12))),
                        TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: totals[i] / peak),
                            duration: Duration(milliseconds: 400 + 60 * i),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => Container(
                                width: 19,
                                height: 3 + v * 68,
                                margin: const EdgeInsets.symmetric(vertical: 5),
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(7),
                                    color: AppColors.accent(context, purple)
                                        .withValues(alpha: i == 5 ? 1 : .55)))),
                        Text('${months[i].month}/${months[i].year % 100}',
                            style: const TextStyle(fontSize: 12))
                      ])))
          ])
        ]));
  }

  // FV | Display a dashboard metric
  Widget _statBox(IconData icon, String label, String value,
          {VoidCallback? onTap}) =>
      SizedBox(
        width: MediaQuery.sizeOf(context).width.clamp(0, 440).toDouble() * .90,
        child: Material(
          color: AppColors.panel(context, panel),
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Row(
                children: [
                  CircleAvatar(
                      backgroundColor: AppColors.accent(context, purple)
                          .withValues(alpha: .12),
                      child:
                          Icon(icon, color: AppColors.accent(context, purple))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        AppText(label,
                            style: TextStyle(
                                fontSize: 16,
                                color: AppColors.muted(context),
                                fontFamily: accountFont,
                                fontWeight: FontWeight.normal)),
                        const SizedBox(height: 3),
                        AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            child: Text(value,
                                key: ValueKey(value),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                    fontSize: 22,
                                    height: 1.2,
                                    fontWeight: FontWeight.normal,
                                    fontFamily: accountFont,
                                    color: AppColors.ink(context)))),
                      ])),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right,
                        size: 18, color: AppColors.accent(context, purple)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );

  // FV | Show management actions
  Widget _managementButtons(BuildContext context) => Container(
        width: MediaQuery.sizeOf(context).width.clamp(0, 440).toDouble() * .90,
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
        decoration: BoxDecoration(
            color: AppColors.panel(context, panel),
            borderRadius: BorderRadius.circular(25)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dashboardButton('Manage System',
                () => Navigator.pushNamed(context, '/adminSystem')),
          ],
        ),
      );

  Widget _dashboardButton(String label, VoidCallback onPressed) =>
      OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          side: BorderSide(color: AppColors.ink(context)),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
                child: AppText(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.ink(context),
                      fontSize: 16,
                      fontFamily: accountFont,
                      fontWeight: FontWeight.normal,
                    ))),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 28),
          ],
        ),
      );

  // FV | Sign out the admin
  Widget _logoutButton(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: SizedBox(
            width: 120,
            height: 42,
            child: ElevatedButton(
              onPressed: () async {
                await AuthService.logout();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: brown,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
              ),
              child: const AppText('Logout',
                  style: TextStyle(fontWeight: FontWeight.normal)),
            ),
          ),
        ),
      );
}

// FV | Switch admin tabs
Widget adminBottomNav(BuildContext context, int index) {
  const purple = Color(0xFF914C6A);

  return BottomNavigationBar(
    currentIndex: index,
    elevation: 0,
    selectedItemColor: AppColors.ink(context),
    unselectedItemColor: AppColors.ink(context),
    type: BottomNavigationBarType.fixed,
    backgroundColor: AppColors.panel(context, Colors.white),
    onTap: (i) {
      if (i == index) return;
      final route = ['/adminDashboard', '/adminUsers', '/adminSystem'][i];
      if (i == 0) {
        Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);
      } else {
        Navigator.pushNamedAndRemoveUntil(
            context, route, (r) => r.settings.name == '/adminDashboard');
      }
    },
    items: [
      BottomNavigationBarItem(
        icon: Icon(Icons.stacked_line_chart,
            color: AppColors.accent(context, purple)),
        label: tr('Dashboard'),
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.groups, color: AppColors.accent(context, purple)),
        label: tr('Users'),
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.settings, color: AppColors.accent(context, purple)),
        label: tr('System'),
      ),
    ],
  );
}
