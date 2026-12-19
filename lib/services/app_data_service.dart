import 'recent_records.dart';
import 'account_archive.dart';
import 'event_notification_service.dart';
import 'dart:async';

import 'subscription_access.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class AppDataService {
  static final FirebaseFirestore firestore = FirebaseFirestore.instance;
  static final FirebaseAuth auth = FirebaseAuth.instance;
  static const cloudImagesEnabled =
      bool.fromEnvironment('FIREBASE_STORAGE_ENABLED');
  static String? get uid => auth.currentUser?.uid;
  static String? get email => auth.currentUser?.email;

  // FV | Require a signed-in user
  static User requireUser() {
    final user = auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
          code: 'unauthenticated', message: 'Please sign in again.');
    }
    return user;
  }

  static Map<String, dynamic> _identity(User user) =>
      {'uid': user.uid, 'email': user.email};
  // FV | Add an event to the current batch
  static void _history(WriteBatch batch, User user, String title,
      {Map<String, dynamic>? measurements}) {
    final historyRef = firestore.collection('history').doc();
    RecentRecords.add((r, d) => batch.set(r, d), historyRef, user.uid);
    batch.set(historyRef, {
      ..._identity(user),
      'title': title,
      if (measurements != null)
        'editData': {'measurements': Map<String, dynamic>.from(measurements)},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> addHistory(String title) async {
    final user = requireUser();
    final batch = firestore.batch();
    _history(batch, user, title);
    await batch.commit();
  }

  // FV | Save recommendation text and images
  static Future<void> saveRecommendation(
      {required bool design,
      required String answer,
      List<Uint8List> images = const [],
      required Map<String, String> measurements,
      required String skinTone}) async {
    final user = requireUser();
    final batch = firestore.batch();
    final ref = firestore.collection('history').doc();
    final id = AccountArchive.key(ref.id);
    final originals = [
      for (int i = 0; i < images.length; i++)
        AccountArchive.store(
            batch, user, '${id}_$i', 'recommendation', images[i], ref.id)
    ];
    final data = <String, dynamic>{
      'archiveId': id,
      ..._identity(user),
      'title': design ? 'Design recommendations' : 'Avatar recommendations',
      'createdAt': FieldValue.serverTimestamp(),
      'editData': {
        if (!design) 'measurements': Map.of(measurements),
        'outfitDetails': {
          'action': 'recommendation',
          'images': originals,
          'skinTone': skinTone,
          'recommendations': answer
        }
      }
    };
    RecentRecords.add((r, d) => batch.set(r, d), ref, user.uid);
    batch.set(ref, data);
    AccountArchive.index((r, d) => batch.set(r, d), ref.id, data);
    await batch.commit();
  }

  // FV | Update the latest measurements
  static void _writeMeasurements(
      void Function(DocumentReference<Map<String, dynamic>>,
              Map<String, dynamic>, SetOptions)
          write,
      User user,
      Map<String, dynamic> values) {
    write(
        firestore.collection('measurements').doc(user.uid),
        {
          ...values,
          ..._identity(user),
          if (values.keys.any((k) => k.endsWith('ImagePath')))
            'imageStorage':
                cloudImagesEnabled ? 'firebase_storage' : 'firestore',
          'updatedAt': FieldValue.serverTimestamp()
        },
        SetOptions(merge: true));
  }

  // FV | Save the original result and a preview
  static Future<void> saveGeneration(String title, Uint8List bytes, String kind,
      {String? recordId,
      Map<String, dynamic>? editData,
      Map<String, dynamic>? profileMeasurements}) async {
    final user = requireUser();
    if (recordId != null && !recordId.startsWith('${user.uid}_'))
      throw StateError('Session changed');
    String? preview;
    for (final width in [320, 240, 160]) {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          if (png != null && png.lengthInBytes <= 525000) {
            preview = base64Encode(
                png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
            break;
          }
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
    if (preview == null) throw StateError('Preview unavailable');
    // FV | Check for an existing result before saving
    final record = firestore.collection('history').doc(recordId);
    if (recordId != null &&
        (await record.get(const GetOptions(source: Source.server))).exists) {
      await EventNotificationService.enqueue(
          'generation', record.id, 'تم حفظ التصميم | Design saved');
      return;
    }
    final batch = firestore.batch();
    if (profileMeasurements != null)
      RecentRecords.add((r, d) => batch.set(r, d),
          firestore.collection('measurements').doc(user.uid), user.uid);
    if (profileMeasurements != null)
      _writeMeasurements(
          (r, d, o) => batch.set(r, d, o), user, profileMeasurements);
    final id = AccountArchive.key(record.id);
    final data = <String, dynamic>{
      'archiveId': id,
      ...AccountArchive.store(batch, user, id, kind, bytes, record.id),
      ..._identity(user),
      'title': title.length > 500 ? title.substring(0, 500) : title,
      'kind': kind,
      'previewBase64': preview,
      if (editData != null) 'editData': editData,
      'createdAt': FieldValue.serverTimestamp(),
    };
    RecentRecords.add((r, d) => batch.set(r, d), record, user.uid);
    batch.set(record, data);
    AccountArchive.index((r, d) => batch.set(r, d), record.id, data);
    await batch.commit();
    await EventNotificationService.enqueue('generation', record.id,
        'تم إنشاء التصميم بنجاح | Your design has been created.');
  }

  // FV | Save measurements and their history
  static Future<void> saveOrUpdateMeasurements(
      {required Map<String, dynamic> measurements}) async {
    final user = requireUser();
    final ref = firestore.collection('history').doc();
    await firestore.runTransaction((tx) async {
      final prior =
          (await tx.get(firestore.collection('measurements').doc(user.uid)))
                  .data() ??
              {};
      Map<String, dynamic> clean(Map<String, dynamic> values) => Map.of(values)
        ..removeWhere((k, _) =>
            k.endsWith('ImagePath') ||
            const ['email', 'uid', 'updatedAt', 'imageStorage'].contains(k));
      final data = <String, dynamic>{
        ..._identity(user),
        'createdAt': FieldValue.serverTimestamp(),
        'archiveId': AccountArchive.key(ref.id),
        'title': 'Measurements saved / updated',
        'editData': {
          'measurements': clean({...prior, ...measurements}),
          if (prior.isNotEmpty)
            'outfitDetails': {
              'action': 'edit',
              'previousMeasurements': clean(prior)
            }
        }
      };
      RecentRecords.add((r, d) => tx.set(r, d),
          firestore.collection('measurements').doc(user.uid), user.uid);
      _writeMeasurements((r, d, o) => tx.set(r, d, o), user, measurements);
      RecentRecords.add((r, d) => tx.set(r, d), ref, user.uid);
      tx.set(ref, data);
      AccountArchive.index((r, d) => tx.set(r, d), ref.id, data);
    });
  }

  static Future<String> saveUploadedClothPath(String imagePath) =>
      saveImage(imagePath, 'cloth');

  // FV | Store an uploaded photo and its reference
  static Future<String> saveImage(String imagePath, String kind,
      {bool secondary = false}) async {
    final user = requireUser();
    if (kind != 'cloth' && kind != 'personal') {
      throw ArgumentError('Unknown image type');
    }
    var savedPath = imagePath;
    final batch = firestore.batch();
    final record = firestore.collection('history').doc();
    final id = AccountArchive.key(record.id);
    if (!cloudImagesEnabled) {
      final stored = AccountArchive.store(batch, user, id, kind,
          await File(imagePath).readAsBytes(), record.id);
      savedPath = stored['imageRef'] as String;
    }
    if (cloudImagesEnabled) {
      final file = File(imagePath);
      if (await file.length() >= 5 * 1024 * 1024) {
        throw Exception('Choose an image smaller than 5 MB.');
      }
      final extension = imagePath.split('.').last.toLowerCase();
      final mime = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp'
      }[extension];
      if (mime == null) throw Exception('Choose a JPEG, PNG or WebP image.');
      final ref = FirebaseStorage.instance.ref(
          'users/${user.uid}/$kind/${DateTime.now().microsecondsSinceEpoch}.$extension');
      await ref.putFile(file, SettableMetadata(contentType: mime));
      // Store an authenticated storage reference, not a public download token.
      savedPath = 'gs://${ref.bucket}/${ref.fullPath}';
    }
    RecentRecords.add((r, d) => batch.set(r, d), record, user.uid);
    // A second piece has its own archive. Preserve the first upload pointer.
    if (!secondary) {
      batch.set(
          firestore.collection('user_uploads').doc(user.uid),
          {
            ..._identity(user),
            kind == 'cloth' ? 'clothImagePath' : 'personalImagePath': savedPath,
            'imageStorage':
                cloudImagesEnabled ? 'firebase_storage' : 'firestore',
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true));
      RecentRecords.add((r, d) => batch.set(r, d),
          firestore.collection('user_uploads').doc(user.uid), user.uid);
    }
    batch.set(record, {
      ..._identity(user),
      'title': '$kind image uploaded',
      'createdAt': FieldValue.serverTimestamp(),
      'archiveId': id
    });
    await batch.commit();
    return savedPath;
  }

  // FV | Listen for subscription changes
  static Stream<Map<String, dynamic>?> subscriptionStream() {
    late StreamController<Map<String, dynamic>?> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? listener;
    Timer? timer;
    List<Map<String, dynamic>> records = [];
    void emit() => controller.add(SubscriptionAccess.active(records));
    controller = StreamController(onListen: () {
      listener = firestore
          .collection('payments')
          .where('uid', isEqualTo: requireUser().uid)
          .snapshots()
          .listen((snapshot) {
        records = snapshot.docs.map((d) => d.data()).toList();
        emit();
      }, onError: controller.addError);
      timer = Timer.periodic(const Duration(seconds: 1), (_) => emit());
    }, onCancel: () async {
      timer?.cancel();
      await listener?.cancel();
    });
    return controller.stream;
  }

  // FV | Check for an active subscription
  static Future<bool> hasActiveSubscription() async {
    final records = await firestore
        .collection('payments')
        .where('uid', isEqualTo: requireUser().uid)
        .get(const GetOptions(source: Source.server));
    return SubscriptionAccess.active(records.docs.map((d) => d.data())) != null;
  }

  // FV | Read the selected plan from the catalog
  static Future<String> saveSubscription({required String planId}) async {
    final user = requireUser();
    final plan = (await firestore
            .collection('plans')
            .doc(planId)
            .get(const GetOptions(source: Source.server)))
        .data();
    if (plan == null || SubscriptionAccess.planMonths(plan) == 0) {
      throw Exception('This plan is no longer available.');
    }
    final ref = firestore.collection('subscriptions').doc();
    final batch = firestore.batch();
    RecentRecords.add((r, d) => batch.set(r, d), ref, user.uid);
    batch.set(ref, {
      ..._identity(user),
      'currency': 'OMR',
      'planId': planId,
      'plan': plan['name'],
      'price': plan['price'],
      'durationMonths': SubscriptionAccess.planMonths(plan),
      'features': plan['features'] ?? '',
      'status': 'selected',
      'createdAt': FieldValue.serverTimestamp()
    });
    _history(batch, user, 'Subscription selected: ${plan['name']}');
    await batch.commit();
    return ref.id;
  }

  // FV | Link a demo payment to its subscription
  static Future<void> savePayment(
      {required String subscriptionId,
      required String brand,
      required String last4}) async {
    final user = requireUser();
    final sub = (await firestore
            .collection('subscriptions')
            .doc(subscriptionId)
            .get(const GetOptions(source: Source.server)))
        .data();
    if (sub == null || sub['uid'] != user.uid) {
      throw Exception('Choose a subscription first.');
    }
    final payment = firestore.collection('payments').doc(subscriptionId);
    // One request per subscription; an interrupted retry does not duplicate it.
    if ((await payment.get(const GetOptions(source: Source.server))).exists) {
      await EventNotificationService.enqueue(
          'payment', payment.id, 'تم حفظ الدفع | Payment saved');
      return;
    }
    final batch = firestore.batch();
    if (await hasActiveSubscription())
      throw StateError('You already have an active subscription.');
    final months = SubscriptionAccess.planMonths(sub);
    // FV | Do not create a zero-length payment for an incomplete legacy plan.
    if (months == 0) throw StateError('This plan is no longer available.');
    final now = DateTime.now().toUtc();
    const offset = Duration(hours: 4);
    final end =
        SubscriptionAccess.expiry(now.add(offset), months).subtract(offset);
    final dates = {
      'startsAt': Timestamp.fromDate(now),
      'expiresAt': Timestamp.fromDate(end)
    };
    RecentRecords.add((r, d) => batch.set(r, d), payment, user.uid);
    batch.update(firestore.collection('subscriptions').doc(subscriptionId), {
      ...dates,
      'paymentId': payment.id,
      'registeredAt': FieldValue.serverTimestamp()
    });
    batch.set(payment, {
      ...dates,
      'currency': 'OMR',
      'method': 'demo_card',
      // FV | Store only the card brand and last four digits
      'demoCard': {'brand': brand, 'last4': last4},
      ..._identity(user),
      'subscriptionId': subscriptionId,
      'planId': sub['planId'],
      'plan': sub['plan'],
      'amount': sub['price'],
      'durationMonths': SubscriptionAccess.planMonths(sub),
      'features': sub['features'] ?? '',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp()
    });
    _history(batch, user, 'Payment request submitted (not charged)');
    await batch.commit();
    await EventNotificationService.enqueue('payment', payment.id,
        'تم تسجيل الدفع التجريبي: ${sub['price']} OMR، ${SubscriptionAccess.planMonths(sub)} شهر | Demo payment recorded: ${sub['price']} OMR, ${SubscriptionAccess.planMonths(sub)} months.');
  }

  // FV | Save feedback and its timestamp
  static Future<void> sendFeedback(String message,
      {required int rating}) async {
    final user = requireUser();
    if (rating < 1 ||
        rating > 5 ||
        message.trim().isEmpty ||
        message.trim().length > 4000) {
      throw ArgumentError('Enter feedback and a rating from 1 to 5.');
    }
    final batch = firestore.batch();
    final feedbackRef = firestore.collection('feedback').doc();
    RecentRecords.add((r, d) => batch.set(r, d), feedbackRef, user.uid);
    batch.set(feedbackRef, {
      ..._identity(user),
      'message': message.trim(),
      'rating': rating,
      'createdAt': FieldValue.serverTimestamp()
    });
    _history(batch, user, 'Feedback sent');
    await batch.commit();
  }

  // FV | Stream the current user's history
  static Stream<QuerySnapshot> userHistoryStream() {
    final user = requireUser();
    return firestore
        .collection('history')
        .where('uid', isEqualTo: user.uid)
        .snapshots();
  }
}
