import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountArchive {
  static const prefix = 'firestore://';
  static const partSize = 700000;
  static const maxBytes = 12 * partSize;
  static FirebaseFirestore get db => FirebaseFirestore.instance;

  // Default console ordering is ascending ID. Use server createdAt for queries.
  // FV | Sort newer archive IDs first
  static String key(String id, [int? milliseconds]) =>
      '${9999999999999 - (milliseconds ?? DateTime.now().millisecondsSinceEpoch)}_$id';

  // FV | Split the original image without compression
  static List<Uint8List> split(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes)
      throw ArgumentError('Image size');
    return [
      for (int i = 0; i < bytes.length; i += partSize)
        Uint8List.sublistView(bytes, i, (i + partSize).clamp(0, bytes.length))
    ];
  }

  // FV | Store image parts and metadata
  static Map<String, dynamic> store(WriteBatch batch, User user, String id,
      String kind, Uint8List bytes, String historyId) {
    final ref = db.collection('image_storage').doc(id);
    final parts = split(bytes);
    batch.set(ref, {
      'uid': user.uid,
      'email': user.email,
      'kind': kind,
      'historyId': historyId,
      'createdAt': FieldValue.serverTimestamp(),
      'partCount': parts.length,
      'byteLength': bytes.length
    });
    for (int i = 0; i < parts.length; i++) {
      batch.set(ref.collection('parts').doc(i.toString().padLeft(2, '0')),
          {'bytes': Blob(parts[i])});
    }
    return {'imageRef': '$prefix$id', 'partCount': parts.length};
  }

  // FV | Verify ownership and rebuild the image
  static Future<Uint8List> read(String path) async {
    if (!path.startsWith(prefix)) throw FormatException('Invalid image');
    final id = path.substring(prefix.length);
    if (id.isEmpty || id.contains('/')) throw FormatException('Invalid image');
    final ref = db.collection('image_storage').doc(id);
    final meta = (await ref.get()).data();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || meta == null || meta['uid'] != uid)
      throw StateError('Image unavailable');
    final chunks =
        await ref.collection('parts').orderBy(FieldPath.documentId).get();
    final bytes = BytesBuilder(copy: false);
    if (chunks.size != meta['partCount']) throw StateError('Incomplete image');
    for (final chunk in chunks.docs) {
      bytes.add((chunk['bytes'] as Blob).bytes);
    }
    if (bytes.length != meta['byteLength'] ||
        FirebaseAuth.instance.currentUser?.uid != uid)
      throw StateError('Invalid image');
    return bytes.takeBytes();
  }

  // FV | Link history to the archive
  static void index(
      void Function(
              DocumentReference<Map<String, dynamic>>, Map<String, dynamic>)
          write,
      String historyId,
      Map<String, dynamic> data) {
    final saved = data['editData'] as Map?;
    if (saved == null) return;
    final details = saved['outfitDetails'];
    final measures = saved['measurements'];
    final id = data['archiveId'] as String;
    final common = {
      'uid': data['uid'],
      'email': data['email'],
      'createdAt': data['createdAt'],
      'historyId': historyId,
      'title': data['title'],
      if (data['kind'] != null) 'kind': data['kind'],
      if (data['imageRef'] != null) 'imageRef': data['imageRef']
    };
    void add(String name, Map<String, dynamic> fields) =>
        write(db.collection(name).doc(id), {...common, ...fields});
    if (measures is Map && measures.isNotEmpty) {
      // FV | Save measurement history
      add('measurement_history', {
        'measurements': measures,
        if (details is Map && details['previousMeasurements'] != null)
          'previousMeasurements': details['previousMeasurements']
      });
    }
    if (data['kind'] == 'avatar' || data['kind'] == 'clothes') {
      add(data['kind'] == 'avatar' ? 'generated_avatars' : 'clothing_designs',
          {'editData': saved});
    }
    if (details is Map && details['action'] == 'edit') {
      // FV | Record values before and after editing
      add('edit_history', {
        'before': details['previousMeasurements'] ?? {},
        'after': measures ?? {},
        'sourceHistoryId': details['sourceHistoryId'],
        'changes': details['changes'] ?? '',
        'outfitDetails': details
      });
    }
  }

  // Only invoked after the owner confirms an explicit history deletion.
  // FV | Delete the result and linked records
  static Future<void> removeHistory(Map<String, dynamic> item) async {
    final id = item['id'] as String;
    final batch = db.batch();
    final date = item['createdAt'];
    final archive = item['archiveId'] ??
        (date is Timestamp ? key(id, date.millisecondsSinceEpoch) : null);
    final saved = item['editData'];
    final details = saved is Map ? saved['outfitDetails'] : null;
    final measures = saved is Map ? saved['measurements'] : null;
    if (archive != null) {
      for (final group in [
        if (item['kind'] == 'avatar') 'generated_avatars',
        if (item['kind'] == 'clothes') 'clothing_designs',
        if (measures is Map && measures.isNotEmpty) 'measurement_history',
        if ((details is Map && details['action'] == 'edit') ||
            (item['archiveId'] == null &&
                RegExp(r'^Edited\s', caseSensitive: false)
                    .hasMatch(item['title'] ?? '')))
          'edit_history'
      ]) {
        final ref = db.collection(group).doc(archive);
        if (item['archiveId'] != null) {
          batch.delete(ref);
        } else {
          // Older history may predate the migration.
          final found = await db
              .collection(group)
              .where('uid', isEqualTo: FirebaseAuth.instance.currentUser!.uid)
              .where(FieldPath.documentId, isEqualTo: archive)
              .limit(1)
              .get();
          if (found.docs.isNotEmpty) batch.delete(ref);
        }
      }
    }
    void removeImage(Map data) {
      final path = data['imageRef'];
      if (path is! String || !path.startsWith(prefix)) return;
      final ref =
          db.collection('image_storage').doc(path.substring(prefix.length));
      for (int i = 0; i < (data['partCount'] as int); i++) {
        batch.delete(ref.collection('parts').doc(i.toString().padLeft(2, '0')));
      }
      batch.delete(ref);
    }

    removeImage(item);
    if (details is Map && details['images'] is List) {
      for (final image in details['images']) {
        removeImage(image);
      }
    }
    batch.delete(db.collection('history').doc(id));
    await batch.commit();
  }
}
