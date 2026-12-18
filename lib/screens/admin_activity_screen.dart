import '../constants/app_theme.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import '../services/notification_service.dart';
import '../widgets/history_preview.dart';
import '../widgets/feedback_message.dart';

typedef ActivityDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

class AdminFeedbackBell extends StatefulWidget {
  const AdminFeedbackBell(this.db, this.uid, {super.key});
  final FirebaseFirestore db;
  final String uid;
  @override
  State<AdminFeedbackBell> createState() => _AdminFeedbackBellState();
}

class _AdminFeedbackBellState extends State<AdminFeedbackBell> {
  final read = <String>{};
  Set<String>? known;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;
  String get key => 'admin.feedback.read.${widget.uid}';
  int unread = 0;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted)
        setState(() {
          read.addAll(prefs.getStringList(key) ?? []);
          unread = known?.difference(read).length ?? 0;
        });
    });
    subscription = widget.db
        .collection('feedback')
        .orderBy('createdAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      if (!mounted || snapshot.metadata.isFromCache) return;
      final ids = snapshot.docs.map((d) => d.id).toSet();
      final fresh = known == null ? <String>{} : ids.difference(known!);
      setState(() {
        known = ids;
        unread = ids.difference(read).length;
      });
      if (fresh.isNotEmpty) {
        final item = snapshot.docs.firstWhere((d) => fresh.contains(d.id));
        NotificationService.showBanner(tr('Received feedback'), onTap: () {
          if (mounted) open(item);
        });
      }
    }, onError: (Object e) {
      if (mounted) setState(() => failed = true);
    });
  }

  void open(ActivityDoc doc) {
    if (!mounted) return;
    if (read.add(doc.id)) {
      setState(() => unread = known?.difference(read).length ?? 0);
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setStringList(key, read.toList()));
    }
    Navigator.push(
        context,
        accountRoute(
            builder: (_) => Scaffold(
                appBar: AppBar(title: const AppText('Received feedback')),
                body: SafeArea(
                    child: SingleChildScrollView(
                        child: FeedbackMessage(doc.data()))))));
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: tr('Notifications'),
      icon: Badge(
          isLabelVisible: unread > 0 || failed,
          label: Text(failed ? '!' : '$unread'),
          child: const Icon(Icons.notifications_outlined)),
      onPressed: () => Navigator.push(
          context,
          accountRoute(
              builder: (_) => AdminActivityScreen(widget.db,
                  openFeedback: open, read: read))));
}

class AdminActivityScreen extends StatefulWidget {
  const AdminActivityScreen(this.db,
      {this.openFeedback, this.read = const {}, super.key});
  final FirebaseFirestore db;
  final void Function(ActivityDoc)? openFeedback;
  final Set<String> read;
  @override
  State<AdminActivityScreen> createState() => _AdminActivityScreenState();
}

class _AdminActivityScreenState extends State<AdminActivityScreen> {
  int limit = 25;
  bool get feedback => widget.openFeedback != null;
  Stream<QuerySnapshot<Map<String, dynamic>>> load() => widget.db
      .collection(feedback ? 'feedback' : 'history')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots();
  late Stream<QuerySnapshot<Map<String, dynamic>>> feed = load();
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
        appBar: AppBar(
            title: AppText(feedback ? 'Notifications' : 'Recent activity')),
        body: SafeArea(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: feed,
                builder: (context, snap) {
                  if (snap.hasError)
                    return const Center(child: AppText('Unavailable'));
                  if (!snap.hasData)
                    return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty)
                    return Center(
                        child: AppText(
                            feedback ? 'No feedback yet' : 'No history yet'));
                  return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: docs.length + (docs.length == limit ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i == docs.length)
                          return TextButton(
                              onPressed: () => setState(() {
                                    limit += 25;
                                    feed = load();
                                  }),
                              child: const AppText('Show more'));
                        final doc = docs[i], d = doc.data();
                        final time =
                            (d['createdAt'] as Timestamp?)?.toDate().toLocal();
                        final unread =
                            feedback && !widget.read.contains(doc.id);
                        return Card(
                            key: ValueKey(doc.id),
                            child: ListTile(
                                leading: feedback
                                    ? Icon(unread
                                        ? Icons.mark_email_unread_outlined
                                        : Icons.mark_email_read_outlined)
                                    : SizedBox(
                                        width: 42,
                                        height: 48,
                                        child: HistoryPreview(d)),
                                title: AppText(
                                    feedback
                                        ? 'Received feedback'
                                        : d['title'] ?? 'Activity',
                                    style: TextStyle(
                                        fontWeight: unread
                                            ? FontWeight.bold
                                            : FontWeight.normal)),
                                subtitle: Text(
                                    textDirection: TextDirection.ltr,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                    "${d['email'] ?? d['uid']}\n${time?.toString().split('.').first ?? tr('Saving date...')}"),
                                onTap: () {
                                  if (feedback) {
                                    widget.openFeedback!(doc);
                                    setState(() {});
                                  } else {
                                    showHistoryResult(context, d);
                                  }
                                }));
                      });
                })));
  }
}
