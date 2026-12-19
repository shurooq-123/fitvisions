import '../services/account_archive.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import '../services/app_data_service.dart';
import '../services/subscription_access.dart';
import '../services/recommendation_look.dart';
import '../widgets/assistant_answer.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../services/avatar_prompt.dart';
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

class AiAssistanceScreen extends StatefulWidget {
  const AiAssistanceScreen(
      {super.key,
      this.recommendations = false,
      this.designRecommendations = false,
      this.request,
      this.imageGenerator,
      this.initialMeasurements = const {},
      this.clothingContext = '',
      this.referenceImage,
      this.initialGender});
  final AvatarGender? initialGender;
  final bool recommendations;
  final bool designRecommendations;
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
  List<RecommendationLook> recommendationLooks = [];
  String skinTone = 'No preference';
  AvatarGender? gender;
  bool manualCategory = false;
  bool tryingOn = false;
  Uint8List? savedOutfit;
  static const skinTones = ['Fair', 'Light', 'Medium', 'Tan', 'Deep'];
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

  // FV | Restore saved recommendations
  Future<void> loadProfile() async {
    try {
      owner = FirebaseAuth.instance.currentUser?.uid;
      if (owner != null) {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted) return;
        final cached = prefs.getString(
            'recommendations.${widget.designRecommendations ? 'design.' : ''}$owner');
        if (cached != null && widget.clothingContext.isEmpty) {
          final data = jsonDecode(cached) as Map<String, dynamic>;
          // FV | Restore the selected category with its saved design.
          if (widget.designRecommendations) {
            gender ??= AvatarGender.values
                .where((option) => option.name == data['gender'])
                .firstOrNull;
          }
          recommendation = data['answer'] as String?;
          try {
            recommendationLooks =
                RecommendationLook.parse(recommendation ?? '');
          } catch (_) {
            recommendationLooks = [];
          }
          recommendedAt = data['at'] as String?;
          skinTone = skinTones.contains(data['skinTone'])
              ? data['skinTone'] as String
              : 'No preference';
          for (final path in (data['imagePaths'] as List? ?? const [])) {
            final file = File(path as String);
            if (await file.exists()) {
              recommendationImages.add(await file.readAsBytes());
            }
          }
        }
        if (!widget.designRecommendations && measurements.isEmpty) {
          final doc = await FirebaseFirestore.instance
              .collection('measurements')
              .doc(owner)
              .get();
          if (!mounted) return;
          final data = doc.data() ?? {};
          gender ??= data['gender'] == 'male'
              ? AvatarGender.male
              : data['gender'] == 'female'
                  ? AvatarGender.female
                  : null;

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
          final clothingPath = data['clothImagePath'];
          if (clothingPath is String && clothingPath.isNotEmpty) {
            if (clothingPath.startsWith(AccountArchive.prefix)) {
              savedOutfit = await AccountArchive.read(clothingPath);
            } else if (clothingPath.startsWith('gs://') ||
                clothingPath.startsWith('https://')) {
              savedOutfit = await FirebaseStorage.instance
                  .refFromURL(clothingPath)
                  .getData(10 * 1024 * 1024);
            } else if (await File(clothingPath).exists()) {
              savedOutfit = await File(clothingPath).readAsBytes();
            }
          }
        }
      }
    } catch (_) {
      error =
          'Could not load saved measurements. Please reopen this page to retry.';
    } finally {
      if (mounted) setState(() => loadingProfile = false);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  // Only navigate to known app destinations, never to URLs returned by AI.
  // FV | Link replies to relevant screens
  Widget answerLink(String question, String answer) {
    final ar = AppLanguage.locale.value.languageCode == 'ar';
    Widget link(String en, String arabic, String route) => TextButton.icon(
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: Text(ar ? arabic : en,
              style: const TextStyle(decoration: TextDecoration.underline)),
          onPressed: () {
            if (route == '/recommendations') {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          const AiAssistanceScreen(recommendations: true)));
            } else {
              Navigator.pushNamed(context, route);
            }
          },
        );
    Widget? destination(String text) {
      final q = text.toLowerCase().replaceAll(RegExp(r'[ً-ْـ]'), '');
      bool has(String pattern) => RegExp(pattern).hasMatch(q);
      if (has(
          r'subscription|subscrib|\bplans?\b|pricing|renew|payment|\bpay\b|expir|اشتراك|اشترك|باق[ةت]|باقات|خطط|الدفع|أدفع|ادفع|تجديد')) {
        return link(
            'View subscription plans', 'عرض باقات الاشتراك', '/subscription');
      }
      if (has(r'password|كلمة المرور|كلمة السر')) {
        if (has(r'forgot|reset|نسيت|استعادة'))
          return link('Reset password', 'استعادة كلمة المرور', '/forgot');
        return link('Change password', 'تغيير كلمة المرور', '/changePassword');
      }
      if (has(r'feedback|report a problem|ملاحظات|تقييم التطبيق|بلاغ'))
        return link('Send feedback', 'إرسال ملاحظات', '/feedback');
      if (has(r'notification|إشعار|اشعار|تنبيهات'))
        return link('Open notifications', 'فتح الإشعارات', '/notifications');
      if (has(
          r'history|\bedit\b|saved|save my generated|download|السجل|سجلي|أعدل|اعدل|تعديل|أحفظ|احفظ|المحفوظ'))
        return link('Open history', 'فتح السجل', '/history');
      if (has(r'recommendation|توصيات|اقتراحات'))
        return link('View recommendations', 'عرض التوصيات', '/recommendations');
      if (has(
          r'design clothes|design an outfit|create clothes|تصميم|أصمم|اصمم'))
        return link('Design clothes', 'تصميم الملابس', '/createClothes');
      if (has(
          r'avatar|try on|try-on|measure|clothing size|upload clothes|أفاتار|افاتار|أفتار|افتار|مقاس|قياس|أجرب|اجرب|رفع صورة الملابس'))
        return link('Generate avatar', 'إنشاء أفاتار', '/generateAvatar');
      if (has(
          r'profile|language|dark mode|light mode|الملف الشخصي|ملفي|اللغة|الوضع الداكن|الوضع الفاتح'))
        return link('Open profile', 'فتح الملف الشخصي', '/profile');
      if (has(r'about fitvisions|عن التطبيق'))
        return link('About FitVisions', 'عن التطبيق', '/about');
      return null;
    }

    return destination(question) ??
        destination(answer) ??
        const SizedBox.shrink();
  }

  // FV | Answer subscription questions from account data
  Future<String?> planAnswer(String question) async {
    if (widget.recommendations || widget.request != null) return null;
    final ar = AppLanguage.locale.value.languageCode == 'ar';
    final personal = RegExp(
            r'my (current )?(plan|subscription)|when .*expir|اشتراكي|باقتي',
            caseSensitive: false)
        .hasMatch(question);
    final plans = RegExp(
            r'subscription plans?|available plans?|pricing|باق[ةت] الاشتراك(?:ات)?|باقات|خطط الاشتراك|اسعار الاشتراك|أسعار الاشتراك',
            caseSensitive: false)
        .hasMatch(question);
    if (!personal && !plans) return null;
    try {
      final lines = <String>[];
      if (personal) {
        final current = await AppDataService.subscriptionStream().first;
        lines.add(current == null
            ? (ar ? 'لا يوجد اشتراك نشط.' : 'You have no active subscription.')
            : '${ar ? "باقتك" : "Your plan"}: ${tr(current["plan"].toString())} • ${ar ? "تنتهي" : "Expires"} ${(current["expiresAt"] as DateTime).toLocal().toString().split(" ").first}');
      }
      final docs = await FirebaseFirestore.instance
          .collection('plans')
          .orderBy('price')
          .get();
      for (final doc in docs.docs) {
        final d = doc.data();
        final months = SubscriptionAccess.planMonths(d);
        if (months > 0 && d['price'] is num)
          lines.add(
              '${tr(d["name"].toString())} • ${d["price"]} ${ar ? "ر.ع." : "OMR"} • $months ${ar ? "شهر" : "month(s)"}');
      }
      lines.add(ar
          ? 'من الملف الشخصي افتحي الاشتراك واختاري الباقة. الدفع تجريبي والتجديد بعد انتهاء الاشتراك.'
          : 'Open Profile → Subscription and select a plan. Payment is simulated. Renew after expiry.');
      return lines.join('\n');
    } catch (_) {
      return ar
          ? 'تعذّر تحميل الباقات. افتحي الاشتراك من الملف الشخصي.'
          : 'Plans are unavailable. Open Profile → Subscription to retry.';
    }
  }

  // FV | Download a recommended outfit
  Future<void> saveLook(Uint8List bytes) async {
    var message = 'Could not save the image.';
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await const MethodChannel('fitvisions/downloads')
              .invokeMethod<String>(
                  'savePreview',
                  png!.buffer
                      .asUint8List(png.offsetInBytes, png.lengthInBytes));
          message = 'Saved to Downloads / FitVisions.';
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {}
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(message)));
  }

  Future<void> send() async {
    if (busy || loadingProfile) return;
    // FV | Require a skin tone for recommendations
    if (widget.recommendations && !skinTones.contains(skinTone)) {
      setState(() => error = 'Please select your skin tone.');
      return;
    }
    final text = widget.recommendations
        ? widget.designRecommendations
            ? 'Recommend three variations within the same garment category using only my previous design choices, outfit reference and selected skin tone. Do not use body measurements, height, weight, body shape or clothing size.'
            : 'Recommend three variations within the exact same clothing category and regional construction as my outfit, suited to my measurements, with different colour palettes for my selected skin tone. Preserve signature cuts; colour-only variation is acceptable for fixed traditional or graduation clothing.'
        : input.text.trim();
    if (text.isEmpty ||
        (widget.recommendations &&
            !widget.designRecommendations &&
            !validAvatarMeasurements(measurements))) {
      setState(() => error = widget.recommendations
          ? 'Save valid measurements in Generate Avatar before requesting recommendations.'
          : 'Enter your question.');
      return;
    }
    // FV | Require an explicit clothing category for older saved looks.
    if (widget.recommendations && gender == null) {
      setState(() => error = 'Select Female or Male.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final pending = [
      ...messages.where((m) => m['local'] == null),
      {'role': 'user', 'content': text}
    ];
    try {
      // FV | Check plan data before asking AI
      final localAnswer = await planAnswer(text);
      final answer = localAnswer ??
          await (widget.request ?? AiGenerationService.assistance)(
              // FV | Choose chat or recommendations
              widget.recommendations ? '/recommendations' : '/chat',
              {
                'language': AppLanguage.locale.value.languageCode,
                if (widget.recommendations) ...{
                  // FV | Send measurements only for avatar recommendations
                  if (!widget.designRecommendations)
                    'measurements': measurements,
                  'recommendationMode':
                      widget.designRecommendations ? 'design' : 'avatar',
                  'skinTone': skinTone,
                  'structuredLooks': true,
                  if (gender != null) 'gender': gender!.name,
                  if ((widget.referenceImage ?? savedOutfit) != null)
                    'image': await AiGenerationService.reference(
                        (widget.referenceImage ?? savedOutfit)!),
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
      // FV | Parse suggested looks
      final looks = widget.recommendations
          ? RecommendationLook.parse(answer)
          : <RecommendationLook>[];
      final visuals = <Uint8List>[];
      final imagePaths = <String>[];
      if (widget.recommendations &&
          (widget.request == null || widget.imageGenerator != null)) {
        for (var index = 0; index < 3; index++) {
          final visual = await (widget.imageGenerator ??
                  AiGenerationService.generate)(
              'Create ONE complete clothing look, option ${index + 1} of 3, using exactly this option: ${looks[index].imageInstructions}. Render the specified cut, textile texture, weight and drape visibly; do not use the other options. Category and reference construction override any conflicting advice. Distinct colours are sufficient; never invent a different garment type. Use only ${gender!.name} clothing. Show one photorealistic adult ${gender!.subject} fashion model wearing the complete outfit, with visible face and hands matching the explicitly selected $skinTone skin tone consistently. Do not copy the reference person skin tone. No text or collages. Styling goal: $text. ${widget.designRecommendations ? 'Use a fixed standard display body. Base styling ONLY on the supplied design choices and skin tone. No measurement, height, weight, body-shape or size advice.' : 'Body measurements in centimetres: ${jsonEncode(measurements)}. Adjust fit gently to these proportions without changing garment identity, length, sleeves, layers or signature embroidery.'} Colour-only variations are allowed. Preserve the ${gender!.name} category even if the reference model differs. User-selected skin tone: $skinTone; use the flattering colour suggestions from the advice. Preserve the SAME garment category and regional construction as the reference and context: ${widget.clothingContext}. Use exactly the reference category: female Omani three-piece means knee-length dishdasha, visible embroidered sirwal and embroidered lihaf with EXACTLY the same base hue and shade. Preserve vivid patterned Breesam silk and raised chest/cuff SHAK beadwork. Dhofari means one velvet dress with ankle-length front, long rear train, chest/cuff/hem embroidery and NO visible trousers. Mukhawar means a long flowing dress with raised chest and cuff SHAK bead/crystal work and matching sheila, NO train. Sewn beadwork is part of the garment, not optional jewellery. Male Omani means an ankle-length collarless dishdasha, never a female three-piece. Keep the reference headwear: kumma is an embroidered cap; mussar is woven wrapped headwear fully covering the cap. Preserve the selected type and colour, never substitute one for the other or show a bare head. Never mix these constructions or substitute a sari, shalwar kameez or western outfit. Graduation stays a plain long-sleeved academic gown with no traditional embroidery or jewellery. Add regional jewellery only to traditional clothing. Natural anatomy, two arms and hands, intact fabric, clean seams; no fused limbs, duplicate garments, warped hems or floating ornaments. Use a different flattering colour palette in each of the 3 options, coordinated with the selected skin tone. Show the full garments without cropping.',
              [
                if ((widget.referenceImage ?? savedOutfit) != null)
                  (widget.referenceImage ?? savedOutfit)!
              ]);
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
          // FV | Save recommendations to history
          await AppDataService.saveRecommendation(
                  design: widget.designRecommendations,
                  images: visuals,
                  answer: answer,
                  measurements: measurements,
                  skinTone: skinTone.toString())
              .timeout(const Duration(seconds: 60));
        } catch (_) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: AppText(
                    'Could not confirm saving recommendations to history.')));
        }
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'recommendations.${widget.designRecommendations ? 'design.' : ''}$owner',
              jsonEncode({
                'answer': answer,
                'imagePaths': imagePaths,
                'skinTone': skinTone,
                'gender': gender?.name,
                'at': recommendedAt,
                'measurements': measurements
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
          recommendationLooks = looks;
        } else {
          messages
            ..add({
              if (localAnswer != null) 'local': 'true',
              'role': 'user',
              'content': text
            })
            ..add({
              if (localAnswer != null) 'local': 'true',
              'role': 'assistant',
              'content': answer
            });
          input.clear();
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => error = e
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('FormatException: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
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
            if (!widget.recommendations)
              const AppText(
                  'Ask about uploading clothes, virtual fitting or using FitVisions.'),
            if (loadingProfile) const LinearProgressIndicator(),
            if (widget.recommendations) ...[
              if (!widget.designRecommendations)
                PrototypePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppText('Your measurements',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 12, runSpacing: 8, children: [
                        for (final key in [
                          'Height',
                          'Chest',
                          'Waist',
                          'Hips',
                          'Shoulders'
                        ])
                          if (measurements[key]?.isNotEmpty == true)
                            Text(
                                '${tr(key)}: ${measurements[key]} ${tr('cm')}'),
                      ]),
                      if (!loadingProfile &&
                          !validAvatarMeasurements(measurements))
                        const AppText(
                            'Save valid measurements in Generate Avatar before requesting recommendations.'),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (!loadingProfile &&
                  widget.initialGender == null &&
                  (gender == null || manualCategory)) ...[
                DropdownButtonFormField<AvatarGender>(
                  initialValue: gender,
                  decoration:
                      InputDecoration(labelText: tr('Gender / clothing style')),
                  items: [
                    for (final option in AvatarGender.values)
                      DropdownMenuItem(
                          value: option,
                          child: AppText(
                              option == AvatarGender.male ? 'Male' : 'Female')),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => setState(() {
                            manualCategory = true;
                            gender = value;
                            error = null;
                          }),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                key: ValueKey(skinTone),
                initialValue: skinTones.contains(skinTone) ? skinTone : null,
                decoration: InputDecoration(labelText: tr('Skin tone')),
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
                // FV | Show suggested questions
                for (final q in [
                  'How can I create my avatar?',
                  'How can I try on clothes virtually?',
                  'How can I measure my body correctly?',
                  'How can I find my recommended clothing size?',
                  'What subscription plans are available?',
                  'How do I upload clothes?',
                  'How do I edit my avatar?',
                  'Why is AI not connected?',
                  'How do I choose a subscription plan?',
                  'How do I pay for my subscription?',
                  'How do I renew my subscription?',
                  'Where can I see when my subscription expires?',
                  'How do I save my generated result?',
                  'How do I get clothing recommendations?'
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
            for (final (index, message) in messages.indexed)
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
                            if (message['role'] == 'assistant') ...[
                              AssistantAnswer(message['content']!),
                              if (index > 0)
                                answerLink(messages[index - 1]['content']!,
                                    message['content']!)
                            ] else
                              SelectableText(message['content']!)
                          ]))),
            if (!widget.recommendations)
              TextField(
                  controller: input,
                  enabled: !busy,
                  maxLength: 2000,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(labelText: tr('Your question'))),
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
                          for (var index = 0;
                              index < recommendationImages.length;
                              index++) ...[
                            ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child:
                                    Image.memory(recommendationImages[index])),
                            TextButton.icon(
                                onPressed: () =>
                                    saveLook(recommendationImages[index]),
                                icon: const Icon(Icons.download),
                                label: const AppText('Download')),
                            if (index < recommendationLooks.length) ...[
                              const SizedBox(height: 8),
                              Text(
                                  '${tr('Cut')}: ${recommendationLooks[index].cut}'),
                              Text(
                                  '${tr('Fabric')}: ${recommendationLooks[index].fabric}'),
                              Text(
                                  '${tr("Matching colours")}: ${recommendationLooks[index].colours}'),
                            ],
                            const SizedBox(height: 16),
                          ],
                          const SizedBox(height: 8),
                          AppText(
                              widget.designRecommendations
                                  ? 'Colours based on your skin tone and design choices.'
                                  : 'Cuts and colours inspired by your measurements and skin tone.',
                              textAlign: TextAlign.center),
                        ])
                      : widget.request != null
                          ? Column(children: [
                              for (final look in recommendationLooks) ...[
                                Text('${tr('Cut')}: ${look.cut}'),
                                Text('${tr('Fabric')}: ${look.fabric}')
                              ]
                            ])
                          : const AppText(
                              'Refresh to see your recommendations as images.')),
            if (messages.isNotEmpty)
              TextButton(
                  onPressed: busy ? null : () => setState(messages.clear),
                  child: const AppText('Clear conversation')),
          ])));
}
