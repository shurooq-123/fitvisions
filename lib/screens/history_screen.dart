import '../widgets/fashion_backdrop.dart';
import '../services/app_language.dart';
import 'dart:convert';
import 'ai_generation_screen.dart';
import '../services/avatar_gender.dart';
import '../constants/app_colors.dart';
import '../widgets/prototype_ui.dart';
import '../widgets/history_preview.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/app_data_service.dart';
import '../services/history_feed.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.history});
  final Stream<QuerySnapshot>? history;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final Stream<List<Map<String, dynamic>>> feed;
  @override
  void initState() {
    super.initState();
    feed = widget.history != null
        ? widget.history!.map((snapshot) => mergeHistory(
            snapshot.docs.map((d) => d.data() as Map<String, dynamic>).toList(),
            []))
        : historyFeed(
            AppDataService.userHistoryStream(),
            AppDataService.firestore
                .collection('subscriptions')
                .where('uid', isEqualTo: AppDataService.requireUser().uid)
                .snapshots());
  }

  String search = '';
  bool newestFirst = true;
  String dateLabel(dynamic value) {
    final date = value is Timestamp
        ? value.toDate().toLocal()
        : value is DateTime
            ? value.toLocal()
            : DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Date unavailable';
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    return '${tr(days[date.weekday - 1])}, ${two(date.day)}/${two(date.month)}/${date.year} • ${two(date.hour)}:${two(date.minute)}';
  }

  void showDetails(Map<String, dynamic> data) =>
      showHistoryResult(context, data);

  void editResult(Map<String, dynamic> data) {
    try {
      final bytes = base64Decode(data['previewBase64'] as String);
      final saved = Map<String, dynamic>.from(data['editData'] as Map? ?? {});
      final avatar = data['kind'] == 'avatar';
      final measurements = Map<String, String>.from(
          (saved['measurements'] as Map? ?? {})
              .map((k, v) => MapEntry(k.toString(), v.toString())));
      if (avatar && measurements.isEmpty) {
        for (final key in ['Height', 'Chest', 'Waist', 'Hips', 'Shoulders']) {
          measurements[key] = '';
        }
      }
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => AiGenerationScreen(
                    title: avatar ? 'Edit avatar' : 'Edit clothing design',
                    prompt: saved['prompt']?.toString() ??
                        'Edit the saved clothing image while preserving the person and garment identity.',
                    outfitDetails: saved['outfitDetails']?.toString() ?? '',
                    avatar: avatar,
                    measurements: measurements,
                    avatarGender: saved['gender'] == 'male'
                        ? AvatarGender.male
                        : saved['gender'] == 'female'
                            ? AvatarGender.female
                            : null,
                    initialOutput: bytes,
                    openHistoryEditor: true,
                    compactDesignResult: !avatar,
                  )));
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Could not open this saved image.')));
    }
  }

  static const bg = Color(0xFFFAF0F3);

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
      backgroundColor: AppColors.page(context, bg),
      body: FashionBackdrop(
          child: SafeArea(
        child: Column(
          children: [
            Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_ios, size: 30))),
            const SizedBox(height: 25),
            const AppText(
              'History',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 25),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: TextField(
                onChanged: (value) =>
                    setState(() => search = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: trError('Search history or date'),
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: AppColors.field(context, const Color(0xFFFFFAF8)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
            DropdownButton<bool>(
                isExpanded: true,
                value: newestFirst,
                items: const [
                  DropdownMenuItem(
                      value: true,
                      child: Row(children: [
                        Icon(Icons.south),
                        SizedBox(width: 8),
                        AppText('Latest')
                      ])),
                  DropdownMenuItem(
                      value: false,
                      child: Row(children: [
                        Icon(Icons.north),
                        SizedBox(width: 8),
                        AppText('Oldest')
                      ]))
                ],
                onChanged: (v) => setState(() => newestFirst = v ?? true)),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: feed,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                        child: AppText(
                            'Could not load history. Check your connection and try again.'));
                  }
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  final items = snapshot.data!
                      .where((item) =>
                          '${item['title'] ?? ''} ${dateLabel(item['createdAt'])}'
                              .toLowerCase()
                              .contains(search))
                      .toList();

                  if (!newestFirst) {
                    final reversed = items.reversed.toList();
                    items
                      ..clear()
                      ..addAll(reversed);
                  }
                  if (items.isEmpty) {
                    return Center(
                      child: AppText(
                        search.isEmpty
                            ? 'No history yet'
                            : 'No matching history',
                        style: const TextStyle(fontSize: 18),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final data = items[index];

                      final title = data['title'] ?? 'Activity';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.panel(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.adaptive(
                                  context,
                                  const Color(0xFFEAD7DF),
                                  const Color(0xFF624554))),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x1085465F),
                                blurRadius: 12,
                                offset: Offset(0, 4))
                          ],
                        ),
                        child: InkWell(
                            onTap: () {
                              showDetails(data);
                            },
                            child: Row(
                              children: [
                                SizedBox(
                                    width: 65,
                                    height: 65,
                                    child: HistoryPreview(data)),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: AppText(
                                    "$title\n${dateLabel(data['createdAt'])}",
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontFamily: 'sans-serif',
                                    ),
                                  ),
                                ),
                                if (['avatar', 'clothes']
                                        .contains(data['kind']) &&
                                    data['previewBase64'] is String)
                                  IconButton(
                                      tooltip: tr('Edit'),
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => editResult(data)),
                                const Icon(Icons.arrow_forward_ios,
                                    color: Colors.grey, size: 24),
                              ],
                            )),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      )),
      bottomNavigationBar: bottomNav(context),
    );
  }

  Widget bottomNav(BuildContext context) => const PrototypeNav(index: 2);
}
