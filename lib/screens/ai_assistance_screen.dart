import 'ai_generation_screen.dart';
import '../services/avatar_prompt.dart';
import '../services/app_data_service.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import '../services/app_language.dart';
import '../services/ai_generation_service.dart';
import '../services/body_size_presets.dart';
import '../widgets/prototype_ui.dart';
import '../widgets/measurement_guide.dart';

class AiAssistanceScreen extends StatefulWidget {
  const AiAssistanceScreen(
      {super.key,
      this.recommendations = false,
      this.request,
      this.imageGenerator,
      this.initialMeasurements = const {},
      this.clothingContext = '',
      this.referenceImage,
      this.initialGender});
  final AvatarGender? initialGender;
  final bool recommendations;
  final Future<Uint8List> Function(String, List<Uint8List>)? imageGenerator;
  final Uint8List? referenceImage;
  final Map<String, String> initialMeasurements;
  final String clothingContext;
  final Future<String> Function(String, Map<String, dynamic>)? request;
  @override
  State<AiAssistanceScreen> createState() => _AiAssistanceScreenState();
}

class _AiAssistanceScreenState extends State<AiAssistanceScreen> {
  final input = TextEditingController();
  final messages = <Map<String, String>>[];
  Map<String, String> measurements = {};
  bool busy = false;
  String? error, recommendation;
  List<Uint8List> recommendationImages = [];
  String skinTone = 'No preference';
  AvatarGender? gender;
  bool tryingOn = false;
  static const skinTones = [
    'No preference',
    'Fair',
    'Light',
    'Medium',
    'Tan',
    'Deep'
  ];
  String? owner, recommendedAt;
  bool loadingProfile = false;
  @override
  void initState() {
    super.initState();
    measurements = Map.of(widget.initialMeasurements);
    gender = widget.initialGender;
    if (widget.recommendations && widget.request == null) {
      loadingProfile = true;
      loadProfile();
    }
  }

  Future<void> loadProfile() async {
    try {
      owner = FirebaseAuth.instance.currentUser?.uid;
      if (owner != null) {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted) return;
        final cached = prefs.getString('recommendations.$owner');
        if (cached != null && widget.clothingContext.isEmpty) {
          final data = jsonDecode(cached) as Map<String, dynamic>;
          recommendation = data['answer'] as String?;
          recommendedAt = data['at'] as String?;
          input.text = data['preferences'] as String? ?? '';
          skinTone = skinTones.contains(data['skinTone'])
              ? data['skinTone'] as String
              : 'No preference';
          gender = data['gender'] == 'male'
              ? AvatarGender.male
              : data['gender'] == 'female'
                  ? AvatarGender.female
                  : null;
          for (final path in (data['imagePaths'] as List? ?? const [])) {
            final file = File(path as String);
            if (await file.exists()) {
              recommendationImages.add(await file.readAsBytes());
            }
          }
        }
        if (measurements.isEmpty) {
          final doc = await FirebaseFirestore.instance
              .collection('measurements')
              .doc(owner)
              .get();
          if (!mounted) return;
          final data = doc.data() ?? {};
          measurements = {
            for (final e in {
              'Height': 'height',
              'Chest': 'chest',
              'Waist': 'waist',
              'Hips': 'hip',
              'Shoulders': 'shoulders'
            }.entries)
              e.key: '${data[e.value] ?? ''}'
          };
        }
      }
    } catch (_) {
      error = 'Could not load saved preferences. You can enter them below.';
    } finally {
      if (mounted) setState(() => loadingProfile = false);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy) return;
    final text = input.text.trim().isEmpty && widget.clothingContext.isNotEmpty
        ? 'Suggest complementary clothing, colours and styles.'
        : input.text.trim();
    if (text.isEmpty ||
        (widget.recommendations && !validAvatarMeasurements(measurements))) {
      setState(() => error = widget.recommendations
          ? 'Enter valid measurements and your preferences.'
          : 'Enter your question.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final pending = [
      ...messages,
      {'role': 'user', 'content': text}
    ];
    try {
      final answer = await (widget.request ?? AiGenerationService.assistance)(
          widget.recommendations ? '/recommendations' : '/chat', {
        'language': AppLanguage.locale.value.languageCode,
        if (widget.recommendations) ...{
          'measurements': measurements,
          'skinTone': skinTone,
          if (gender != null) 'gender': gender!.name,
          if (widget.referenceImage != null)
            'image':
                await AiGenerationService.reference(widget.referenceImage!),
          'preferences': (widget.clothingContext.isEmpty
                  ? text
                  : '${widget.clothingContext}. $text')
              .substring(
                  0,
                  (widget.clothingContext.isEmpty
                          ? text
                          : '${widget.clothingContext}. $text')
                      .length
                      .clamp(0, 500))
        } else
          'messages': (pending.length > 11
                  ? pending.sublist(pending.length - 11)
                  : pending)
              .map((m) => {
                    'role': m['role'],
                    'content': m['content']!.length > 2000
                        ? m['content']!.substring(0, 2000)
                        : m['content']
                  })
              .toList(),
      });
      if (!mounted) return;
      final visuals = <Uint8List>[];
      final imagePaths = <String>[];
      if (widget.recommendations &&
          (widget.request == null || widget.imageGenerator != null)) {
        final visualAdvice =
            answer.length > 4000 ? answer.substring(0, 4000) : answer;
        for (var index = 0; index < 3; index++) {
          final visual = await (widget.imageGenerator ??
                  AiGenerationService.generate)(
              'Create ONE complete clothing look, option ${index + 1} of 3, from this advice: $visualAdvice. Each option should be distinct. Show only one outfit in clean product photography, no people, faces, text or collages. User preferences: $text. Gender category: ${gender?.name ?? "as specified in preferences"}. User-selected skin tone: $skinTone; use the flattering colour suggestions from the advice. Warm white studio backdrop. Show the full garments without cropping.',
              const []);
          if (!mounted) return;
          visuals.add(visual);
          if (owner != null) {
            final dir = await getApplicationSupportDirectory();
            final file = File(
                '${dir.path}/recommendation_${owner}_${DateTime.now().microsecondsSinceEpoch}_$index.png');
            await file.writeAsBytes(visual);
            imagePaths.add(file.path);
          }
        }
      }
      if (!mounted) return;
      if (widget.recommendations &&
          owner != null &&
          FirebaseAuth.instance.currentUser?.uid == owner) {
        recommendedAt = DateTime.now().toIso8601String();
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'recommendations.$owner',
              jsonEncode({
                'answer': answer,
                'imagePaths': imagePaths,
                'skinTone': skinTone,
                'gender': gender?.name,
                'at': recommendedAt,
                'preferences': input.text.trim()
              }));
        } catch (_) {
          /* The generated answer remains available in this session. */
        }
      }
      if (!mounted) return;
      setState(() {
        if (widget.recommendations) {
          recommendation = answer;
          recommendationImages = visuals;
        } else {
          messages
            ..add({'role': 'user', 'content': text})
            ..add({'role': 'assistant', 'content': answer});
          input.clear();
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> tryRecommendation(Uint8List image) async {
    if (busy || tryingOn) return;
    if (!validAvatarMeasurements(measurements) || gender == null) {
      setState(() => error = gender == null
          ? 'Select Female or Male.'
          : 'Enter valid measurements and your preferences.');
      return;
    }
    final selectedMeasurements = Map<String, String>.of(measurements);
    final selectedGender = gender!;
    setState(() {
      tryingOn = true;
      error = null;
    });
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/recommended_try_on_${DateTime.now().microsecondsSinceEpoch}.png');
      await file.writeAsBytes(image);
      final path = await AppDataService.saveImage(file.path, 'cloth');
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => AiGenerationScreen(
                    title: 'Generate Avatar',
                    avatar: true,
                    measuredBodyReference: true,
                    autoGenerate: true,
                    measurements: selectedMeasurements,
                    avatarGender: selectedGender,
                    photos: [path],
                    clothingPhoto: path,
                    outfitDetails:
                        'Selected recommended outfit. Skin tone preference: $skinTone.',
                    prompt: avatarPrompt(selectedMeasurements,
                        clothing: true, person: false),
                  )));
    } catch (_) {
      if (mounted) {
        setState(
            () => error = 'Could not open the selected outfit. Try again.');
      }
    } finally {
      if (mounted) setState(() => tryingOn = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => PrototypePage(
          title: widget.recommendations
              ? (widget.clothingContext.isEmpty
                  ? 'Recommended For You'
                  : 'You May Also Like')
              : 'Help & support',
          nav: false,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppText(widget.recommendations
                ? 'Your measurements and preferences are sent to Cloudflare AI when you request recommendations. Sizes are suggestions; check the brand chart.'
                : 'Ask about uploading clothes, virtual fitting or using FitVisions. Your messages are sent to Cloudflare AI. Do not enter passwords or payment details.'),
            const SizedBox(height: 16),
            if (widget.referenceImage != null)
              const AppText(
                  'The displayed outfit image is sent to AI when you request suggestions.'),
            if (loadingProfile) const LinearProgressIndicator(),
            if (widget.clothingContext.isNotEmpty) Text(widget.clothingContext),
            if (widget.recommendations && !loadingProfile)
              AbsorbPointer(
                  absorbing: busy || tryingOn,
                  child: BodyMeasurements(
                      initialValues: measurements,
                      avatarSizing: true,
                      onChanged: (v) => measurements = v)),
            if (widget.recommendations) ...[
              DropdownButtonFormField<AvatarGender>(
                key: ValueKey(gender),
                initialValue: gender,
                decoration: InputDecoration(labelText: tr('Gender')),
                items: [
                  for (final g in AvatarGender.values)
                    DropdownMenuItem(
                        value: g,
                        child: AppText(
                            g == AvatarGender.female ? 'Female' : 'Male'))
                ],
                onChanged: busy || tryingOn
                    ? null
                    : (v) => setState(() {
                          gender = v;
                          recommendationImages = [];
                          recommendation = null;
                        }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(skinTone),
                initialValue: skinTone,
                decoration:
                    InputDecoration(labelText: tr('Skin tone (optional)')),
                items: [
                  for (final tone in skinTones)
                    DropdownMenuItem(value: tone, child: AppText(tone))
                ],
                onChanged: busy || tryingOn
                    ? null
                    : (v) => setState(() {
                          skinTone = v!;
                          recommendationImages = [];
                          recommendation = null;
                        }),
              ),
              const SizedBox(height: 12),
            ],
            if (!widget.recommendations && messages.isEmpty)
              Wrap(spacing: 8, children: [
                for (final q in [
                  'How do I upload clothes?',
                  'How do I edit my avatar?',
                  'Why is AI not connected?'
                ])
                  ActionChip(
                      label: AppText(q),
                      onPressed: busy
                          ? null
                          : () {
                              input.text = tr(q);
                              send();
                            })
              ]),
            for (final message in messages)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: PrototypePanel(
                      radius: 16,
                      padding: 12,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                                message['role'] == 'user'
                                    ? 'You'
                                    : 'AI assistant',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            SelectableText(message['content']!)
                          ]))),
            TextField(
                controller: input,
                enabled: !busy,
                maxLength: widget.recommendations ? 500 : 2000,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                    labelText: tr(widget.recommendations
                        ? 'Clothing and colour preferences'
                        : 'Your question'))),
            PrototypeButton(
                widget.recommendations ? 'Get recommendations' : 'Send',
                onPressed: busy || tryingOn || loadingProfile ? null : send),
            if (busy) const LinearProgressIndicator(),
            if (error != null) ...[
              AppText(error!, style: const TextStyle(color: Colors.red)),
              TextButton(
                  onPressed: busy ? null : send, child: const AppText('Retry'))
            ],
            if (recommendation != null)
              const AppText('Latest personal recommendations'),
            if (recommendedAt != null)
              Text(MaterialLocalizations.of(context)
                  .formatShortDate(DateTime.parse(recommendedAt!).toLocal())),
            if (recommendation != null)
              Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: recommendationImages.isNotEmpty
                      ? Column(children: [
                          for (final image in recommendationImages) ...[
                            ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.memory(image)),
                            PrototypeButton('Try on with my measurements',
                                onPressed: busy || tryingOn
                                    ? null
                                    : () => tryRecommendation(image)),
                            const SizedBox(height: 16),
                          ],
                          const SizedBox(height: 8),
                          const AppText(
                              'Looks inspired by your measurements and preferences.',
                              textAlign: TextAlign.center),
                        ])
                      : widget.request != null
                          ? SelectableText(recommendation!)
                          : const AppText(
                              'Refresh to see your recommendations as images.')),
            if (messages.isNotEmpty)
              TextButton(
                  onPressed: busy ? null : () => setState(messages.clear),
                  child: const AppText('Clear conversation')),
          ])));
}
