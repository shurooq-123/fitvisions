import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recent_records.dart';

/// Persist event IDs only. Never replay one account's event for another user.
class LoginActivity {
  static const prefix = 'pending.signin.';
  static final _sending = <String>{};
  static Timer? _timer;

  static void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => retry());
    FirebaseAuth.instance.authStateChanges().listen((_) => retry());
  }

  static Future<void> record() async {
    final user = FirebaseAuth.instance.currentUser!;
    final id = FirebaseFirestore.instance.collection('history').doc().id;
    final key = '$prefix${user.uid}.$id';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setInt(key, DateTime.now().millisecondsSinceEpoch)) {
        debugPrint('Could not persist login retry.');
      }
    } catch (_) {
      debugPrint('Login retry storage unavailable.');
    }
    await _send(user, id, key);
  }

  static Future<void> retry() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs
          .getKeys()
          .where((k) => k.startsWith('$prefix${user.uid}.'))) {
        await _send(user, key.split('.').last, key);
      }
    } catch (_) {
      debugPrint('Sign-in log retry pending.');
    }
  }

  // FV | Reuse the same document after a timeout or an app restart.
  static Future<void> _send(User user, String id, String key) async {
    if (FirebaseAuth.instance.currentUser?.uid != user.uid ||
        !_sending.add(key)) return;
    try {
      final db = FirebaseFirestore.instance;
      final ref = db.collection('history').doc('${user.uid}_$id');
      await db.runTransaction((tx) async {
        if ((await tx.get(ref)).exists) return;
        tx.set(ref, {
          'uid': user.uid,
          'email': user.email,
          'title': 'Signed in',
          'createdAt': FieldValue.serverTimestamp(),
        });
        RecentRecords.add((r, d) => tx.set(r, d), ref, user.uid);
      });
      await (await SharedPreferences.getInstance()).remove(key);
    } finally {
      _sending.remove(key);
    }
  }
}
