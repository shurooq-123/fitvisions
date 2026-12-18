import '../services/app_data_service.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'saved_image.dart';
import 'zoomable_result.dart';

class HistoryPreview extends StatelessWidget {
  const HistoryPreview(this.data, {super.key});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    if (data['kind'] == 'subscription') {
      return Icon(Icons.workspace_premium, color: AppColors.accent(context));
    }
    final encoded = data['previewBase64'];
    if (encoded is String && encoded.isNotEmpty) {
      try {
        return Image.memory(base64Decode(encoded),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.broken_image_outlined));
      } catch (_) {
        return const Icon(Icons.broken_image_outlined);
      }
    }
    if (data['imagePath'] is String) return SavedImage(data['imagePath']);
    return Icon(Icons.history, color: AppColors.accent(context));
  }
}

// FV | Open the original image when available
void showHistoryResult(BuildContext context, Map<String, dynamic> data) {
  final full = data['imageRef'] is String && data['uid'] == AppDataService.uid;
  final saved = data['editData'];
  final measures = saved is Map ? saved['measurements'] : null;
  final details = saved is Map ? saved['outfitDetails'] : null;
  final previous = details is Map ? details['previousMeasurements'] : null;
  showDialog(
      context: context,
      builder: (_) => AlertDialog(
            title: AppText('${data['title'] ?? 'Activity'}'),
            content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                    child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (data['kind'] == 'subscription')
                      AppText(
                          "${data['plan']}\n${data['price']} OMR\nStatus: ${data['status']}\nDemo subscription • No real charge")
                    else if (data['previewBase64'] is String ||
                        data['imagePath'] is String) ...[
                      SizedBox(
                          height: 330,
                          child: SingleChildScrollView(
                              child: ZoomableResult(
                                  child: full
                                      ? SavedImage(data['imageRef'])
                                      : HistoryPreview(data)))),
                      AppText(full ? 'Original image' : 'Saved preview'),
                    ] else if (saved == null && data['kind'] != null)
                      const AppText('No saved image for this older activity.'),
                    if (details is Map &&
                        details['images'] is List &&
                        data['uid'] == AppDataService.uid)
                      for (final image in details['images'])
                        SizedBox(
                            height: 320,
                            child: ZoomableResult(
                                child: SavedImage(image['imageRef']))),
                    if (details is Map && details['changes'] != null)
                      Text(details['changes'].toString()),
                    if (details is Map && details['recommendations'] != null)
                      Text(details['recommendations'].toString()),
                    if (measures is Map)
                      for (final e in measures.entries)
                        if (e.value != null &&
                            !e.key.toString().endsWith('ImagePath'))
                          Text(
                              '${tr(e.key.toString())} • ${previous is Map && previous[e.key] != null && previous[e.key] != e.value ? "${previous[e.key]} → " : ""}${e.value}'),
                  ],
                ))),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const AppText('Close'))
            ],
          ));
}
