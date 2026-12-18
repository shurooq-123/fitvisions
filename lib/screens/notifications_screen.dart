import '../widgets/zoomable_result.dart';
import '../widgets/history_preview.dart';
import '../services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/app_data_service.dart';
import '../services/notification_service.dart';
import '../widgets/prototype_ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.notifications, this.markRead});
  final Stream<QuerySnapshot<Map<String, dynamic>>>? notifications;
  final Future<void> Function(String, bool)? markRead;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // FV | Open the item linked to the notification
  void openItem(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final notice = doc.data();
    if (notificationTarget(doc.id) != null) {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => _NoticeDetail(doc.id)));
      return;
    }
    if (!mounted) return;
    if (notice['kind'] == 'subscription') {
      Navigator.pushNamed(context, '/subscription');
      return;
    }
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
                title: AppText('${notice['title'] ?? 'Notification'}'),
                content: SingleChildScrollView(
                    child: AppText('${notice['body'] ?? ''}')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                          MaterialLocalizations.of(context).closeButtonLabel))
                ]));
  }

  final seen = <String>{};
  // FV | Mark visible notifications as read
  void markVisibleRead(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final unread =
        docs.where((d) => d.data()['read'] != true && seen.add(d.id)).toList();
    if (unread.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        for (final doc in unread) {
          if (!mounted) return;
          if (widget.markRead != null) {
            await widget.markRead!(doc.id, true);
          } else {
            await doc.reference.update({'read': true});
          }
        }
      } catch (_) {
        for (final doc in unread) {
          seen.remove(doc.id);
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  AppText('Could not update notification. Please retry.')));
      }
    });
  }

  @override
  Widget build(BuildContext context) => AppLanguage.observe(context, () {
        final id = ModalRoute.of(context)?.settings.arguments;
        if (id is String && notificationTarget(id) != null)
          return _NoticeDetail(id);
        return PrototypePage(
            nav: false,
            title: 'Notifications',
            child: Column(children: [
              ValueListenableBuilder<String?>(
                  valueListenable: NotificationService.status,
                  builder: (_, message, __) => message == null
                      ? const SizedBox.shrink()
                      : Column(children: [
                          AppText(message),
                          const TextButton(
                              onPressed: NotificationService.enable,
                              child: AppText('Retry push connection'))
                        ])),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: widget.notifications ??
                      AppDataService.firestore
                          .collection('notifications')
                          .where('uid',
                              isEqualTo: AppDataService.requireUser().uid)
                          .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const AppText(
                          'Could not load notifications. Check your connection and permissions.');
                    }
                    if (!snapshot.hasData)
                      return const CircularProgressIndicator();
                    final docs = snapshot.data!.docs.toList()
                      ..sort((a, b) => ((b.data()['createdAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              0)
                          .compareTo((a.data()['createdAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              0));
                    markVisibleRead(docs);
                    if (docs.isEmpty)
                      return const AppText('No notifications yet');
                    return Column(
                        children: docs.map((doc) {
                      final d = doc.data();
                      final read = d['read'] == true;
                      final body = '${d['body'] ?? ''}';
                      final parts = body.split('\n\n');
                      final message = parts.length == 2 &&
                              RegExp(r'[\u0600-\u06ff]').hasMatch(parts.first)
                          ? (AppLanguage.locale.value.languageCode == 'ar'
                              ? parts.first
                              : parts.last)
                          : body;
                      final date =
                          (d['createdAt'] as Timestamp?)?.toDate().toLocal();
                      return Card(
                          child: ListTile(
                        onTap: () => openItem(doc),
                        leading: Icon(read
                            ? Icons.notifications_none
                            : Icons.notifications_active),
                        title: AppText('${d['title'] ?? 'Notification'}',
                            style: TextStyle(
                                fontWeight: read
                                    ? FontWeight.normal
                                    : FontWeight.bold)),
                        subtitle:
                            AppText('${tr(message)}\n${date ?? 'Saving date...'}'),
                        trailing: IconButton(
                            tooltip: tr(read ? 'Mark unread' : 'Mark read'),
                            icon: Icon(read
                                ? Icons.mark_email_unread
                                : Icons.mark_email_read),
                            onPressed: () async {
                              try {
                                if (widget.markRead != null) {
                                  await widget.markRead!(doc.id, !read);
                                } else {
                                  // FV | Toggle read status
                                  await doc.reference.update({'read': !read});
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: AppText(
                                              'Could not update notification. Please retry.')));
                                }
                              }
                            }),
                      ));
                    }).toList());
                  })
            ]));
      });
}

(String, String)? notificationTarget(String id) {
  final match =
      RegExp(r'^(generated|payment|renewal|reminder|expired)_([A-Za-z0-9_-]+)$')
          .firstMatch(id);
  if (match == null) return null;
  // FV | Choose the history or payment record
  return (match[1] == 'generated' ? 'history' : 'payments', match[2]!);
}

class _NoticeDetail extends StatefulWidget {
  const _NoticeDetail(this.id);
  final String id;
  @override
  State<_NoticeDetail> createState() => _NoticeDetailState();
}

class _NoticeDetailState extends State<_NoticeDetail> {
  late final target = notificationTarget(widget.id)!;
  late final record =
      AppDataService.firestore.collection(target.$1).doc(target.$2).snapshots();
  @override
  void initState() {
    super.initState();
    AppDataService.firestore
        .collection('notifications')
        .doc(widget.id)
        .update({'read': true}).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final image = target.$1 == 'history';
    return Scaffold(
        appBar:
            AppBar(title: AppText(image ? 'Saved preview' : 'Subscription')),
        body: SafeArea(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: record,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting)
                    return const Center(child: CircularProgressIndicator());
                  final d = snapshot.data?.data();
                  if (d == null || d['uid'] != AppDataService.requireUser().uid)
                    return const Center(child: AppText('Item unavailable'));
                  final date =
                      (d['createdAt'] as Timestamp?)?.toDate().toLocal();
                  final end =
                      (d['expiresAt'] as Timestamp?)?.toDate().toLocal();
                  return ListView(padding: const EdgeInsets.all(18), children: [
                    Text(
                        image
                            ? tr(d['title'] ?? 'Saved preview')
                            : d['plan'] ?? '—',
                        style: Theme.of(context).textTheme.titleLarge),
                    if (date != null) Text(date.toString().split('.').first),
                    // FV | Display the linked result
                    if (image)
                      d['previewBase64'] is String || d['imagePath'] is String
                          ? ZoomableResult(child: HistoryPreview(d))
                          : const Center(
                              child: AppText(
                                  'No saved image for this older activity.'))
                    else ...[
                      ListTile(
                          leading: const Icon(Icons.receipt_long),
                          title: AppText("${d['amount']} OMR"),
                          subtitle: Text(tr(d['status'] ?? 'Unavailable'))),
                      if (end != null)
                        Text(
                            '${tr("Expires")} • ${MaterialLocalizations.of(context).formatFullDate(end)}'),
                      if (d['status'] != 'paid')
                        const AppText('Demo subscription • No real charge'),
                      TextButton(
                          onPressed: () =>
                              Navigator.pushNamed(context, '/subscription'),
                          child: const AppText('Subscription Plans'))
                    ]
                  ]);
                })));
  }
}
