import 'admin_dashboard_screen.dart';
import '../services/record_order.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/subscription_access.dart';

class AdminUserSubscriptionsScreen extends StatefulWidget {
  const AdminUserSubscriptionsScreen(
      {super.key, required this.firestore, this.archive, this.viewHistory});
  final void Function(String, String)? archive, viewHistory;

  final FirebaseFirestore firestore;

  @override
  State<AdminUserSubscriptionsScreen> createState() =>
      _AdminUserSubscriptionsScreenState();
}

class _AdminUserSubscriptionsScreenState
    extends State<AdminUserSubscriptionsScreen> {
  static const background = Color(0xFFFAF0F3);
  static const purple = Color(0xFF914C6A);
  late final users = widget.firestore.collection('users').snapshots();
  late final payments = widget.firestore.collection('payments').snapshots();
  num? filter;
  // FV | Show newest users first
  bool newestFirst = true;
  String query = '';

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Scaffold(
            backgroundColor: AppColors.page(context, background),
            appBar: AppBar(
              backgroundColor: AppColors.page(context, background),
              title: const AppText('Manage Users'),
            ),
            bottomNavigationBar: adminBottomNav(context, 1),
            body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: users,
              builder: (context, userSnapshot) =>
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: payments,
                builder: (context, paymentSnapshot) {
                  if (userSnapshot.hasError || paymentSnapshot.hasError) {
                    return const Center(
                        child:
                            AppText('Could not load users and subscriptions.'));
                  }
                  if (!userSnapshot.hasData || !paymentSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final plans = _latestPlans(paymentSnapshot.data!.docs);
                  final visible = userSnapshot.data!.docs
                      .where((user) =>
                          "${user.data()['firstName']} ${user.data()['lastName']} ${user.data()['email']}"
                              .toLowerCase()
                              .contains(query))
                      .where((user) => user.data()['archived'] != true)
                      .where((user) =>
                          filter == null ||
                          (plans[user.id]?.amount ?? 0) == filter)
                      .toList();
                  // FV | Sort users by date
                  visible.sort((a, b) {
                    final left = a.data(), right = b.data();
                    final datedA = left['createdAt'] is Timestamp;
                    final datedB = right['createdAt'] is Timestamp;
                    if (datedA != datedB) return datedA ? -1 : 1;
                    final order = newestRecordFirst(left, right);
                    if (order == 0) return a.id.compareTo(b.id);
                    return newestFirst ? order : -order;
                  });
                  final prices = {3, 7, ...plans.values.map((p) => p.amount)}
                      .toList()
                    ..sort();
                  return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: visible.length + 1,
                      itemBuilder: (context, index) {
                        if (index > 0) {
                          final user = visible[index - 1];
                          return _userRow(
                              context, user.data(), user.id, plans[user.id]);
                        }
                        return Column(children: [
                          TextField(
                              // FV | Update the user search
                              onChanged: (v) => setState(() => query = v
                                  .trim()
                                  .toLowerCase()
                                  .replaceAll(RegExp(r'\s+'), ' ')),
                              decoration: InputDecoration(
                                  hintText: tr('Search users'),
                                  prefixIcon: const Icon(Icons.search))),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 16,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('${tr("Total Users")} • ${visible.length}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              const AppText('Registration date'),
                              DropdownButton<bool>(
                                value: newestFirst,
                                icon: const Icon(Icons.arrow_drop_down),
                                items: [
                                  for (final first in [true, false])
                                    DropdownMenuItem(
                                        value: first,
                                        child: Text(tr(first
                                            ? "Newest first"
                                            : "Oldest first"))),
                                ],
                                onChanged: (value) {
                                  if (value != null)
                                    setState(() => newestFirst = value);
                                },
                              ),
                            ],
                          ),
                          const AppText(
                              'Latest demo subscription per user · Oman time',
                              textAlign: TextAlign.center),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final (value, label) in [
                                (null, 'All users'),
                                for (final price in prices)
                                  (price, '$price ${tr("OMR")}'),
                                (0, 'No plan')
                              ])
                                ChoiceChip(
                                  label: AppText(label),
                                  selected: filter == value,
                                  selectedColor:
                                      AppColors.accent(context, purple)
                                          .withValues(alpha: 0.18),
                                  backgroundColor: AppColors.panel(
                                      context, const Color(0xFFFFFAF8)),
                                  onSelected: (_) =>
                                      setState(() => filter = value),
                                ),
                            ],
                          ),
                          if (visible.isEmpty)
                            const AppText('No users match this filter.')
                        ]);
                      });
                },
              ),
            ),
          ));

  // FV | Find the latest plan per user
  Map<String, _Plan> _latestPlans(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> records) {
    final plans = <String, _Plan>{};
    for (final record in records) {
      final data = record.data();
      final uid = data['uid'];
      final amount = data['amount'];
      if (!const ['pending', 'demo_active', 'paid'].contains(data['status']) ||
          uid is! String ||
          amount is! num ||
          amount <= 0) {
        continue;
      }
      final stamp = data['createdAt'];
      final date = stamp is Timestamp ? stamp.toDate() : null;
      final previous = plans[uid];
      if (previous != null &&
          (date == null || (previous.date?.isAfter(date) ?? false))) {
        continue;
      }
      final label = data['plan'];
      plans[uid] = _Plan(
        amount == amount.round() ? amount.round() : amount,
        SubscriptionAccess.planMonths(data),
        label is String && label.trim().isNotEmpty
            ? label
            : amount == 3
                ? 'Basic Plan'
                : amount == 7
                    ? 'Premium Plan'
                    : '—',
        date,
        data['email']?.toString() ?? '',
      );
    }
    return plans;
  }

  // FV | Display one user and their plan
  Widget _userRow(BuildContext context, Map<String, dynamic> profile,
      String uid, _Plan? plan) {
    final name =
        '${profile['firstName'] ?? ''} ${profile['lastName'] ?? ''}'.trim();
    final email = (profile['email'] ?? plan?.email ?? '').toString().trim();
    final contact = email.isEmpty ? uid : email;
    final localizations = MaterialLocalizations.of(context);
    String formatDate(DateTime? value) {
      final omanTime = value?.toUtc().add(const Duration(hours: 4));
      return omanTime == null
          ? tr('Date unavailable')
          : '${localizations.formatShortDate(omanTime)} · '
              '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(omanTime), alwaysUse24HourFormat: true)}';
    }

    final date = formatDate(plan?.date);
    final stamp = profile['createdAt'];
    final registration = formatDate(stamp is Timestamp ? stamp.toDate() : null);
    final months = plan?.months ?? 0;
    return Card(
      color: AppColors.panel(context, const Color(0xFFFFFAF8)),
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(22)),
      child: ListTile(
        leading: CircleAvatar(
            radius: 18,
            backgroundColor:
                AppColors.accent(context, purple).withValues(alpha: .10),
            child: Icon(Icons.person_outline,
                color: AppColors.accent(context, purple))),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 14, 6),
        title: Text(name.isEmpty ? contact : name,
            style: TextStyle(
                fontSize: 20,
                height: 1.25,
                fontWeight: FontWeight.normal,
                color: AppColors.ink(context))),
        subtitle: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (name.isNotEmpty && email.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(email,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.normal,
                          color: AppColors.muted(context)))),
            const SizedBox(height: 8),
            Text('${tr("Registration date")}: $registration',
                style:
                    TextStyle(color: AppColors.muted(context), fontSize: 14)),
            if (plan == null)
              const AppText('No subscription')
            else ...[
              Text(
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.normal,
                      color: AppColors.accent(context)),
                  '${tr(plan.name)} · ${plan.amount} ${tr("OMR")} · $months ${tr(months == 1 ? 'month' : 'months')}'),
              Padding(
                  padding: const EdgeInsets.only(top: 3), child: AppText(date)),
            ],
            Wrap(children: [
              if (widget.viewHistory != null)
                IconButton(
                    tooltip: tr('View user history'),
                    icon: const Icon(Icons.history),
                    onPressed: () => widget.viewHistory!(
                        uid, name.isEmpty ? contact : name)),
              if (widget.archive != null)
                IconButton(
                    tooltip: tr('Archive User'),
                    icon: const Icon(Icons.archive_outlined),
                    onPressed: () =>
                        widget.archive!(uid, name.isEmpty ? contact : name)),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Plan {
  const _Plan(this.amount, this.months, this.name, this.date, this.email);

  final num amount;
  final int months;
  final String name;
  final DateTime? date;
  final String email;
}
