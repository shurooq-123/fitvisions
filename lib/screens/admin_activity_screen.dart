import '../constants/app_theme.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import '../services/notification_service.dart';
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
  bool viewing = false;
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
        if (viewing) read.addAll(ids);
        // FV | Count unread feedback
        unread = ids.difference(read).length;
      });
      if (viewing) {
        persistRead();
      } else if (fresh.isNotEmpty) {
        final item = snapshot.docs.firstWhere((d) => fresh.contains(d.id));
        // FV | Open new feedback from the banner
        NotificationService.showBanner(tr('Received feedback'), onTap: () {
          if (mounted) open(item);
        });
      }
    }, onError: (Object e) {
      if (mounted) setState(() => unread = 0);
    });
  }

  // FV | Save read status for this admin
  Future<void> persistRead() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        key, {...?prefs.getStringList(key), ...read}.toList());
  }

  Future<void> showInbox() async {
    setState(() {
      viewing = true;
      // FV | Mark current feedback as read
      if (known != null) read.addAll(known!);
      unread = 0;
    });
    unawaited(persistRead());
    try {
      await Navigator.push(
          context,
          accountRoute(
              builder: (_) => AdminActivityScreen(widget.db,
                  openFeedback: open, read: read)));
    } finally {
      viewing = false;
    }
  }

  // FV | Open the selected feedback
  void open(ActivityDoc doc) {
    if (!mounted) return;
    if (read.add(doc.id)) {
      setState(() => unread = known?.difference(read).length ?? 0);
      unawaited(persistRead());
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
          isLabelVisible: unread > 0,
          label: Text('$unread'),
          child: const Icon(Icons.notifications_outlined)),
      onPressed: showInbox);
}

class AdminActivityScreen extends StatefulWidget {
  const AdminActivityScreen(this.db,
      {required this.openFeedback, this.read = const {}, super.key});
  final FirebaseFirestore db;
  final void Function(ActivityDoc) openFeedback;
  final Set<String> read;
  @override
  State<AdminActivityScreen> createState() => _AdminActivityScreenState();
}

class _AdminActivityScreenState extends State<AdminActivityScreen> {
  int limit = 25;
  // FV | Listen for feedback updates
  Stream<QuerySnapshot<Map<String, dynamic>>> load() => widget.db
      .collection('feedback')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots();
  late Stream<QuerySnapshot<Map<String, dynamic>>> feed = load();
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
        appBar: AppBar(title: const AppText('Notifications')),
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
                    return Center(child: AppText('No feedback yet'));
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
                        final unread = !widget.read.contains(doc.id);
                        return Card(
                            key: ValueKey(doc.id),
                            child: ListTile(
                                leading: Icon(unread
                                    ? Icons.mark_email_unread_outlined
                                    : Icons.mark_email_read_outlined),
                                title: AppText('Received feedback',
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
                                  widget.openFeedback(doc);
                                  setState(() {});
                                }));
                      });
                })));
  }
}
