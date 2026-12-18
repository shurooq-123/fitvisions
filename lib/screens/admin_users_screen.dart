import '../constants/app_theme.dart';
import 'admin_user_subscriptions_screen.dart';
import '../services/app_language.dart';
import '../services/admin_archive_service.dart';
import '../services/subscription_access.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'admin_user_history_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key, this.firestore});
  final FirebaseFirestore? firestore;

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  // FV | Check active plans before archiving
  Future<void> deleteUser(String id) async {
    try {
      final payments = await (widget.firestore ?? FirebaseFirestore.instance)
          .collection('payments')
          .where('uid', isEqualTo: id)
          .get();
      if (SubscriptionAccess.active(payments.docs.map((doc) => doc.data())) !=
          null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: AppText(
                'This user has an active subscription. Wait until it expires.')));
        return;
      }
      await AdminArchiveService.archive(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText('Account archived; transaction records retained.')));
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: AppText(
              ['not-found', 'unavailable', 'unimplemented'].contains(e.code)
                  ? 'Account archiving is unavailable. No records were deleted.'
                  : e.message ?? 'Could not archive this account.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText(
              'Could not contact the server. No records were deleted.')));
    }
  }

  // FV | Confirm account archiving
  void confirmDelete(String id, String name) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const AppText('Archive User'),
          content: AppText(
              'Archive this account? Active subscriptions must expire first. Account: "$name"?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const AppText('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await deleteUser(id);
              },
              child: const AppText('Archive User'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => AdminUserSubscriptionsScreen(
        firestore: widget.firestore ?? FirebaseFirestore.instance,
        archive: confirmDelete,
        // FV | Open the selected user's history
        viewHistory: (id, name) => Navigator.push(
            context,
            accountRoute(
                builder: (_) => AdminUserHistoryScreen(
                    uid: id, name: name, firestore: widget.firestore))),
      );
}
