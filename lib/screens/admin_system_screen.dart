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
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back_ios, size: 28))),
                  const SizedBox(height: 25),
                  const AppText('Manage System',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 30),
                  // FV | Show subscription plans first
                  const AppText('Subscription Plans',
                      style: TextStyle(fontSize: 20)),
                  const SizedBox(height: 16),
                  managementCard(
                      context,
                      'Manage Subscription Plans',
                      Icons.workspace_premium,
                      () => Navigator.pushNamed(context, '/adminPlans')),
                  const SizedBox(height: 16),
                  managementCard(
                      context,
                      'Feedback',
                      Icons.feedback_outlined,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => _FeedbackPage(firestore)))),
                  const SizedBox(height: 30),
                ])),
          ))))),
          bottomNavigationBar: adminBottomNav(context, 2)));

  Widget managementCard(
      BuildContext context, String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 90),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.panel(context, const Color(0xFFFFFAF8)),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: Colors.grey,
              size: 30,
            ),
            SizedBox(width: 18),
            Expanded(
              child: AppText(
                label,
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
}

class _FeedbackPage extends StatefulWidget {
  const _FeedbackPage(this.firestore);
  final FirebaseFirestore? firestore;
  @override
  State<_FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<_FeedbackPage> {
  bool newest = true;
  int rating = 0;
  // FV | Load feedback from Firestore
  late final feed = (widget.firestore ?? FirebaseFirestore.instance)
      .collection('feedback')
      .snapshots();
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
        appBar: AppBar(title: const AppText('Feedback')),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(spacing: 20, children: [
            DropdownButton<bool>(
                value: newest,
                items: const [
                  DropdownMenuItem(value: true, child: AppText('Newest first')),
                  DropdownMenuItem(
                      value: false, child: AppText('Oldest first')),
                ],
                onChanged: (v) => setState(() => newest = v ?? true)),
            DropdownButton<int>(
                value: rating,
                items: [
                  const DropdownMenuItem(
                      value: 0, child: AppText('All ratings')),
                  for (int n = 5; n > 0; n--)
                    DropdownMenuItem(value: n, child: Text('$n ★')),
                ],
                onChanged: (v) => setState(() => rating = v ?? 0)),
          ]),
          feedbackList(newest),
        ])));
  }

  // FV | Build the filtered feedback list
  Widget feedbackList(bool newest) {
    return StreamBuilder<QuerySnapshot>(
      stream: feed,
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

        // FV | Filter by star rating
        final feedbacks = snapshot.data!.docs
            .where((doc) =>
                rating == 0 ||
                int.tryParse('${(doc.data() as Map)['rating']}') == rating)
            .toList()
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
            child: Center(
              child: AppText(
                  rating == 0 ? 'No feedback yet' : 'No matching feedback'),
            ),
          );
        }

        // FV | Count unique reviewers separately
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
                        // FV | Calculate the average rating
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
