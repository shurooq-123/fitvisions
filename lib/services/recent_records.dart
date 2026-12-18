import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Console: recent / collection / entries. The reference always
/// resolves to the authoritative record, including later changes.
class RecentRecords {
  // FV | Index the latest record
  static void add(
      void Function(
              DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)
          write,
      DocumentReference<Map<String, dynamic>> source,
      String uid) {
    final db = source.firestore;
    final parent = db.collection('recent').doc(source.parent.id);
    final records = parent.collection('entries');
    final suffix = const {
      'measurements',
      'user_uploads',
      'preferences',
      'plans'
    }.contains(source.parent.id)
        ? records.doc().id
        : source.id;
    final id =
        '${9999999999999 - DateTime.now().millisecondsSinceEpoch}_$suffix';
    write(records.doc(id), {
      'record': source,
      'sourceId': source.id,
      'uid': uid,
      'createdAt': FieldValue.serverTimestamp()
    });
  }

  // Local notification senders may run an earlier build until their next restart.
  // FV | Link the notification to its original time
  static Future<void> linkNotice(String uid, String id) async {
    final db = FirebaseFirestore.instance;
    final ref = db.collection('notifications').doc(id);
    final doc = await ref.get();
    final date = doc.data()?['createdAt'];
    if (date is! Timestamp || doc.data()?['uid'] != uid) return;
    final key = '${9999999999999 - date.millisecondsSinceEpoch}_$id';
    await db
        .collection('recent')
        .doc('notifications')
        .collection('entries')
        .doc(key)
        .set({'uid': uid, 'record': ref, 'sourceId': id, 'createdAt': date});
  }

  // FV | Sync user preferences
  static Future<void> savePreferences(SharedPreferences prefs) async {
    if (Firebase.apps.isEmpty) return;
    final language = prefs.getString('fitvisions.language') ?? 'en';
    final darkMode = prefs.getBool('fitvisions.darkMode') ?? false;
    if (FirebaseAuth.instance.currentUser == null) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    final ref = db.collection('preferences').doc(uid);
    final batch = db.batch();
    batch.set(ref, {
      'uid': uid,
      'language': language,
      'darkMode': darkMode,
      'updatedAt': FieldValue.serverTimestamp()
    });
    add((r, d) => batch.set(r, d), ref, uid);
    await batch.commit().timeout(const Duration(seconds: 8));
  }
}
