import 'package:cloud_firestore/cloud_firestore.dart';

// The shared collection also contains administrative events. Only user
// creations should ever reach search, selection and bulk deletion.
List<Map<String, dynamic>> userResults(Iterable<Map<String, dynamic>> records) {
  // FV | Show creations instead of account activity
  final items = records.where((record) {
    final kind = record['kind'];
    if (kind != null) {
      return const {
        'avatar',
        'clothes',
        'design',
        'tryOn',
        'try-on',
        'recommendation'
      }.contains(kind);
    }
    // Earlier generations and saved recommendations have no kind.
    // FV | Include results saved by older versions
    return record['previewBase64'] is String ||
        record['imageRef'] is String ||
        const {'Avatar recommendations', 'Design recommendations'}
            .contains(record['title']) ||
        RegExp(r'^(Generated|Edited) (Generate Avatar|Edit avatar|avatar|clothing design|Edit clothing design|Design Clothes)',
                caseSensitive: false)
            .hasMatch(record['title']?.toString() ?? '');
  }).toList();
  // FV | Sort results by creation time
  items.sort((b, a) =>
      ((a['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0).compareTo(
          (b['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
  return items;
}
