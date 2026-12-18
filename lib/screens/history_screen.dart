import '../constants/app_theme.dart';
import '../services/account_archive.dart';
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
    // FV | Load and filter the user's results
    feed = (widget.history ?? AppDataService.userHistoryStream()).map(
      (snapshot) => userResults(snapshot.docs.map(
        (d) => {...d.data() as Map<String, dynamic>, 'id': d.id},
      )),
    );
  }

  // FV | Track selected results
  final selected = <String>{};
  bool selecting = false, deleting = false;
  String keyOf(Map<String, dynamic> item) => item['id'] as String;
  void toggle(String id) => setState(() {
        if (!selected.add(id)) selected.remove(id);
      });
  // FV | Confirm deletion
  Future<void> removeItems(List<Map<String, dynamic>> targets) async {
    if (targets.isEmpty || deleting) return;
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('${tr("Delete from history")} (${targets.length})'),
                content: const AppText(
                    'Selected results will be deleted permanently.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const AppText('Cancel')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const AppText('Delete'))
                ]));
    if (!mounted || ok != true) return;
    setState(() => deleting = true);
    try {
      for (final item in targets) {
        // FV | Remove each selected result and its images
        await AccountArchive.removeHistory(item);
      }
      selected.clear();
      selecting = false;
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                AppText('Could not delete all selected items. Please retry.')));
    } finally {
      if (mounted) setState(() => deleting = false);
    }
  }

  // FV | Format the result title
  String displayTitle(Map<String, dynamic> item) {
    final title = (item['title'] ?? 'Activity').toString().trim();
    return tr(title
        .replaceFirst(RegExp(r'^Generated Generate Avatar'), 'Generated avatar')
        .replaceFirst(
            RegExp(r'^Edited (Generate Avatar|Edit avatar)'), 'Edited avatar')
        .replaceFirst(
            RegExp(r'^Edited Edit clothing design'), 'Edited clothing design'));
  }

  String search = '';
  bool newestFirst = true;
  // FV | Format the date for display and search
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

  // FV | Open result details
  void showDetails(Map<String, dynamic> data) =>
      showHistoryResult(context, data);

  // FV | Restore the image and saved edits
  Future<void> editResult(Map<String, dynamic> data) async {
    try {
      final bytes = data['imageRef'] is String
          ? await AccountArchive.read(data['imageRef'])
          : base64Decode(data['previewBase64'] as String);
      if (!mounted) return;
      final saved = Map<String, dynamic>.from(data['editData'] as Map? ?? {});
      final avatar = data['kind'] == 'avatar';
      final details = saved['outfitDetails'];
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
                    twoPiece: details is Map && details['twoPiece'] == true,
                    clothingRefs:
                        details is Map && details['clothingRefs'] is List
                            ? List<String>.from(details['clothingRefs'])
                            : const [],
                    sourceHistoryId: data['id'] as String?,
                    outfitDetails:
                        (details is Map ? details['description'] : details)
                                ?.toString() ??
                            '',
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Could not open this saved image.')));
    }
  }

  static const bg = Color(0xFFFAF0F3);

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final compact = MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        440;
    return Scaffold(
      backgroundColor: AppColors.page(context, bg),
      body: FashionBackdrop(
          child: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: feed,
          builder: (context, snapshot) {
            // FV | Search by title or date
            final items = (snapshot.data ?? const <Map<String, dynamic>>[])
                .where((item) =>
                    '${displayTitle(item)} ${tr(dateLabel(item['createdAt']))}'
                        .toLowerCase()
                        .contains(search))
                .toList();

            // FV | Reverse the order for oldest first
            if (!newestFirst) {
              final reversed = items.reversed.toList();
              items
                ..clear()
                ..addAll(reversed);
            }

            final chosen =
                items.where((e) => selected.contains(keyOf(e))).toList();
            final all = chosen.length == items.length;
            return Column(children: [
              if (!compact)
                Padding(
                    padding:
                        const EdgeInsetsDirectional.only(start: 4, end: 12),
                    child: Row(children: [
                      IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.arrow_back_ios_new, size: 21)),
                      const Expanded(
                          child: AppText('History',
                              style: TextStyle(
                                  fontFamily: accountFont,
                                  fontSize: 23,
                                  fontWeight: FontWeight.normal))),
                      if (!selecting && items.isNotEmpty)
                        TextButton.icon(
                            icon: const Icon(Icons.delete_sweep_outlined,
                                size: 20),
                            // FV | Delete only the displayed results
                            onPressed:
                                deleting ? null : () => removeItems(items),
                            label: AppText(
                                search.isEmpty
                                    ? 'Clear history'
                                    : 'Delete results',
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.normal)))
                    ])),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
                child: TextField(
                  // FV | Clear selection when the search changes
                  onChanged: (value) => setState(() {
                    selected.clear();
                    search = value.trim().toLowerCase();
                  }),
                  decoration: InputDecoration(
                    hintText: trError('Search history or date'),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor:
                        AppColors.field(context, const Color(0xFFFFFAF8)),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              if (deleting)
                const LinearProgressIndicator()
              else if (items.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: selecting
                        ? SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(children: [
                              TextButton(
                                  onPressed: () => setState(() {
                                        selecting = false;
                                        selected.clear();
                                      }),
                                  child: const AppText('Cancel')),
                              TextButton(
                                  onPressed: () => setState(() {
                                        selected.clear();
                                        if (!all)
                                          // FV | Select all matching results
                                          selected.addAll(items.map(keyOf));
                                      }),
                                  child: AppText(
                                      all ? 'Deselect all' : 'Select all')),
                              TextButton.icon(
                                  icon: const Icon(Icons.delete_outline,
                                      size: 19),
                                  onPressed: chosen.isEmpty
                                      ? null
                                      : () => removeItems(chosen),
                                  label: Text(
                                      '${tr("Delete")} (${chosen.length})')),
                            ]))
                        : Row(children: [
                            Expanded(
                                child: DropdownButtonHideUnderline(
                                    child: DropdownButton<bool>(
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
                                        onChanged: (v) => setState(
                                            () => newestFirst = v ?? true)))),
                            if (compact)
                              IconButton(
                                  tooltip: tr(search.isEmpty
                                      ? 'Clear history'
                                      : 'Delete results'),
                                  icon: const Icon(Icons.delete_sweep_outlined),
                                  onPressed: () => removeItems(items)),
                            TextButton.icon(
                                onPressed: () => setState(() {
                                      selecting = true;
                                      selected.clear();
                                    }),
                                icon: const Icon(Icons.checklist_outlined,
                                    size: 19),
                                label: const AppText('Select'))
                          ])),
              if (snapshot.hasError)
                const Expanded(
                    child: Center(
                        child: AppText(
                            'Could not load history. Check your connection and try again.')))
              else if (!snapshot.hasData)
                const Expanded(
                    child: Center(child: CircularProgressIndicator()))
              else if (items.isEmpty)
                Expanded(
                    child: Center(
                        child: AppText(
                            search.isEmpty
                                ? 'No history yet'
                                : 'No matching history',
                            style: const TextStyle(fontSize: 18))))
              else
                Expanded(
                    child: ListView.builder(
                  key: ValueKey(search),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final data = items[index];

                    final title = displayTitle(data);

                    final id = keyOf(data);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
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
                            if (selecting) {
                              toggle(id);
                            } else {
                              showDetails(data);
                            }
                          },
                          child: Row(children: [
                            if (selecting)
                              Checkbox(
                                  value: selected.contains(id),
                                  onChanged: (_) => toggle(id))
                            else
                              ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                      width: 60,
                                      height: 68,
                                      child: HistoryPreview(data))),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  highlightedHistory(title, search),
                                  const SizedBox(height: 4),
                                  highlightedHistory(
                                      tr(dateLabel(data['createdAt'])), search,
                                      secondary: AppColors.muted(context)),
                                  if (!selecting)
                                    Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          if (['avatar', 'clothes']
                                                  .contains(data['kind']) &&
                                              data['previewBase64'] is String)
                                            IconButton(
                                                tooltip: tr('Edit'),
                                                icon: const Icon(
                                                    Icons.edit_outlined,
                                                    size: 21),
                                                onPressed: deleting
                                                    ? null
                                                    : () => editResult(data)),
                                          IconButton(
                                              tooltip: tr('Delete'),
                                              icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 22),
                                              onPressed: deleting
                                                  ? null
                                                  : () => removeItems([data])),
                                        ])
                                ]))
                          ])),
                    );
                  },
                ))
            ]);
          },
        ),
      )),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : bottomNav(context),
    );
  }

  Widget bottomNav(BuildContext context) => const PrototypeNav(index: 2);
}

// FV | Highlight matching text
Widget highlightedHistory(String value, String query, {Color? secondary}) {
  final style = TextStyle(
      fontSize: secondary == null ? 17 : 14,
      color: secondary,
      fontFamily: accountFont,
      fontWeight: FontWeight.normal,
      height: 1.22);
  if (query.isEmpty) return Text(value, style: style);
  final spans = <TextSpan>[];
  int start = 0;
  for (final m in RegExp(RegExp.escape(query), caseSensitive: false)
      .allMatches(value.replaceAll('\n', ' '))) {
    spans.add(TextSpan(text: value.substring(start, m.start)));
    spans.add(TextSpan(
        text: m.group(0),
        style: const TextStyle(
            backgroundColor: Color(0xffffdf80),
            color: Color(0xff342116),
            fontWeight: FontWeight.normal)));
    start = m.end;
  }
  spans.add(TextSpan(text: value.substring(start)));
  return Text.rich(TextSpan(children: spans), style: style);
}
