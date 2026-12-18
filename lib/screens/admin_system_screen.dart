import '../widgets/fashion_backdrop.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import '../widgets/feedback_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'admin_dashboard_screen.dart';

class AdminSystemScreen extends StatelessWidget {
  const AdminSystemScreen({super.key, this.firestore});
  final FirebaseFirestore? firestore;

  static const bg = Color(0xFFFAF0F3);
  static const purple = Color(0xFF914C6A);

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Scaffold(
          backgroundColor: AppColors.page(context, bg),
          body: FashionBackdrop(
              child: SafeArea(
                  child: SingleChildScrollView(
                      child: Center(
                          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(children: [
                  Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back_ios, size: 28))),
                  const SizedBox(height: 25),
                  const AppText('Manage System',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 30),
                  const AppText('Feedback',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.normal)),
                  const SizedBox(height: 16),
                  Builder(builder: (context) {
                    bool newest = true;
                    return StatefulBuilder(builder: (context, refresh) {
                      return Column(children: [
                        DropdownButton<bool>(
                            isExpanded: true,
                            value: newest,
                            items: const [
                              DropdownMenuItem(
                                  value: true, child: AppText('Newest first')),
                              DropdownMenuItem(
                                  value: false, child: AppText('Oldest first'))
                            ],
                            onChanged: (v) =>
                                refresh(() => newest = v ?? true)),
                        feedbackList(newest)
                      ]);
                    });
                  }),
                  const SizedBox(height: 24),
                  const AppText('Subscription Plans',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.normal)),
                  const SizedBox(height: 16),
                  plansCard(context),
                  const SizedBox(height: 30),
                  const SizedBox(height: 24),
                ])),
          ))))),
          bottomNavigationBar: adminBottomNav(context, 2)));

  void showPayments(BuildContext context) {
    showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
            child: StreamBuilder<QuerySnapshot>(
                stream: (firestore ?? FirebaseFirestore.instance)
                    .collection('payments')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                        child: AppText('Could not load payments.'));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data!.docs.isEmpty) {
                    return const Center(child: AppText('No demo payments yet'));
                  }
                  return ListView(
                      children: snapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return ListTile(
                        title: AppText('${data['plan'] ?? 'Payment'}'),
                        subtitle: AppText(
                            '${data['email'] ?? ''}\n${data['status'] ?? 'Unverified'}'),
                        trailing: AppText('${data['amount'] ?? 0} OMR'));
                  }).toList());
                })));
  }

  // ONE BOX ONLY
  Widget plansCard(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/adminPlans',
        );
      },
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 90),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.panel(context, const Color(0xFFFFFAF8)),
          borderRadius: BorderRadius.circular(25),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.workspace_premium,
              color: Colors.grey,
              size: 30,
            ),
            SizedBox(width: 18),
            Expanded(
              child: AppText(
                'Manage Subscription Plans',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: Colors.grey,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  Widget feedbackList(bool newest) {
    return StreamBuilder<QuerySnapshot>(
      stream: (firestore ?? FirebaseFirestore.instance)
          .collection('feedback')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const AppText(
              'Could not load feedback. Check your connection and admin permissions.');
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final feedbacks = snapshot.data!.docs.toList()
          ..sort((a, b) {
            final at = (a.data() as Map<String, dynamic>)['createdAt'];
            final bt = (b.data() as Map<String, dynamic>)['createdAt'];
            return (newest ? 1 : -1) *
                (bt is Timestamp ? bt.millisecondsSinceEpoch : 0)
                    .compareTo(at is Timestamp ? at.millisecondsSinceEpoch : 0);
          });

        if (feedbacks.isEmpty) {
          return Container(
            width: 285,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.panel(context, const Color(0xFFFFFAF8)),
              borderRadius: BorderRadius.circular(25),
            ),
            child: const Center(
              child: AppText('No feedback yet'),
            ),
          );
        }

        final ratings = <int>[];
        final people = <String>{};
        for (final doc in feedbacks) {
          final d = doc.data() as Map<String, dynamic>;
          final score = int.tryParse('${d['rating']}');
          if (score == null || score < 1 || score > 5) continue;
          ratings.add(score);
          people.add('${d['uid'] ?? d['email'] ?? doc.id}');
        }
        return Column(
          children: [
            if (ratings.isNotEmpty)
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        Text(
                            '${tr("Average rating")}  ${(ratings.reduce((a, b) => a + b) / ratings.length).toStringAsFixed(2)} / 5',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                            '${tr("Reviewers")}: ${people.length} • ${tr("Ratings")}: ${ratings.length}'),
                        for (int i = 5; i > 0; i--)
                          Row(children: [
                            Text('$i ★  '),
                            Expanded(
                                child: LinearProgressIndicator(
                                    value: ratings.where((v) => v == i).length /
                                        ratings.length)),
                            Text('  ${ratings.where((v) => v == i).length}')
                          ])
                      ]))),
            ...feedbacks.map((doc) {
              final data = doc.data() as Map<String, dynamic>;

              return FeedbackMessage(data);
            })
          ],
        );
      },
    );
  }
}
