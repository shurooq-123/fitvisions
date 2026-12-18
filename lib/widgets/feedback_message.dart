import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'package:flutter/material.dart';

class FeedbackMessage extends StatelessWidget {
  const FeedbackMessage(this.data, {super.key});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final raw = data['rating'];
    final rating =
        (raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0).clamp(0, 5);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: AppColors.panel(context, const Color(0xFFFFFAF8)),
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
              bottomRight: Radius.circular(24),
              bottomLeft: Radius.circular(5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.chat_bubble_outline, color: AppColors.accent(context)),
          const SizedBox(width: 10),
          Expanded(
              // FV | Display the reviewer's email
              child: Text('${data['email'] ?? 'User'}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.normal,
                      color: AppColors.ink(context))))
        ]),
        const SizedBox(height: 10),
        Semantics(
            label: '$rating out of 5 stars',
            child: Row(
                children: List.generate(
                    5,
                    (i) => Icon(i < rating ? Icons.star : Icons.star_border,
                        color: Colors.amber, size: 24)))),
        const SizedBox(height: 12),
        // FV | Show the submission time
        if (data['createdAt'] case Timestamp time)
          Builder(builder: (context) {
            final date = time.toDate().toLocal();
            final loc = MaterialLocalizations.of(context);
            return Text(
                '${loc.formatFullDate(date)} • ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}');
          }),
        if (data['name'] != null) Text('${data['name']}'),
        if (data['uid'] != null)
          SelectableText('ID: ${data['uid']}',
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.bodySmall),
        if (data['subject'] != null) Text('${data['subject']}'),
        SelectableText(
            // FV | Read feedback from current or older records
            '${data['message'] ?? data['feedback'] ?? data['comment'] ?? data['details'] ?? tr('No comment')}',
            style: const TextStyle(
                fontSize: 16, height: 1.45, fontWeight: FontWeight.normal)),
      ]),
    );
  }
}
