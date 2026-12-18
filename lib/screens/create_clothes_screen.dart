import '../services/design_mannequin.dart';
import '../services/graduation_design.dart';
import '../services/app_language.dart';
import '../services/avatar_prompt.dart';
import '../constants/app_colors.dart';
import 'package:flutter/material.dart';
import '../widgets/prototype_ui.dart';
import 'ai_generation_screen.dart';
import '../services/dress_reference.dart';
import '../services/omani_outfit.dart';
import '../widgets/favourite_colour_strip.dart';

class CreateClothesScreen extends StatefulWidget {
  const CreateClothesScreen({super.key});
  @override
  State<CreateClothesScreen> createState() => _CreateClothesScreenState();
}

class _CreateClothesScreenState extends State<CreateClothesScreen> {
  final formKey = GlobalKey<FormState>();
  final answers = <String, String>{};
  bool reviewing = false;
  DressReference? dressReference;
  int formRevision = 0;
  bool get male => answers['Gender / clothing style'] == 'Male';
  bool get traditional =>
      femaleRegionalOutfits.contains(answers['Outfit type']);

  static const baseQuestions = <String, List<String>>{
    'Gender / clothing style': ['Female', 'Male'],
    'Age group': [
      'Adult (18–29)',
      'Adult (30–49)',
      'Adult (50–64)',
      'Adult (65+)'
    ],
    'Occasion': [
      'Eid',
      'Bridal dress',
      'Wedding guest',
      'Birthday',
      'Graduation',
      'Work / formal event',
      'Everyday'
    ],
    'Style': ['Evening', 'Party', 'Soft', 'No preference'],
    'Silhouette': ['Bodycon', 'Sheath', 'Mermaid', 'A-line', 'No preference'],
    'Length': ['Short', 'Midi', 'Long', 'No preference'],
    'Neckline': [
      'Round neck',
      'V-neck',
      'High neck',
      'Off-shoulder',
      'Square',
      'Sweetheart',
      'Cowl',
      'Halter',
      'Strapless',
      'Asymmetric',
      'No preference'
    ],
    'Sleeves': ['Sleeveless', 'Short sleeves', 'Long sleeves', 'No preference'],
    'Fit': ['Loose', 'Regular', 'Fitted', 'No preference'],
    'Fabric': [
      'Cotton',
      'Linen',
      'Satin',
      'Silk',
      'Chiffon',
      'Crepe',
      'Lace',
      'No preference'
    ],
    'Favourite colour': [
      'Black',
      'White',
      'Navy',
      'Blue',
      'Green',
      'Red',
      'Pink',
      'Purple',
      'Beige',
      'Brown',
      'Grey',
      'Teal',
      'Gold',
      'Dusty rose',
      'Blush',
      'Mauve',
      'Lavender',
      'Plum',
      'Burgundy',
      'Sage',
      'Emerald',
      'Olive',
      'Mint',
      'Sky blue',
      'Petrol blue',
      'Ivory',
      'Champagne',
      'Caramel',
      'Mocha',
      'Peach',
      'Terracotta',
      'Mustard',
      'Orange',
      'Silver',
      'No preference'
    ],
    'Details': ['Minimal', 'Embroidery', 'Lace', 'Beading', 'No preference'],
  };

  String? get occasion => answers['Occasion'];
  bool get graduation =>
      occasion == 'Graduation' &&
      !traditional &&
      answers['Outfit type'] != 'Graduation dress';
  bool get lockedRegional => traditional && !male;

  // FV | Collect design choices
  Map<String, String> get designDetails => {
        for (final entry in answers.entries)
          if (questions[entry.key]?.contains(entry.value) == true)
            entry.key: entry.value,
        if (graduation) ...{
          'Sleeves': 'Long sleeves',
          'Length': 'Long',
          'Fit': 'Loose',
          'Details': 'No embroidery',
        },
        if (lockedRegional) ...{
          'Length': answers['Outfit type'] == dhofariClothes
              ? 'Ankle-length front; long floor-trailing back'
              : answers['Outfit type'] == traditionalOmaniClothes
                  ? 'Knee-length dishdasha with separate sirwal'
                  : 'Full-length dress',
          'Sleeves': 'Long sleeves',
          'Fabric': answers['Outfit type'] == dhofariClothes
              ? 'Velvet'
              : answers['Outfit type'] == mukhawarClothes
                  ? 'Silk'
                  : 'Breesam (silk)',
          'Construction':
              'Preserve all mandatory regional details from reference',
        },
      };

  String get graduationRules => graduationDesignInstructions(designDetails);

  String get ageGuidance => switch (answers['Age group']) {
        'Adult (18–29)' => 'Use contemporary styling for a younger adult.',
        'Adult (30–49)' => 'Use refined, tailored styling for a middle adult.',
        'Adult (50–64)' =>
          'Use classic lines and a comfortable fit for a mature adult.',
        'Adult (65+)' =>
          'Show an older adult and favor comfortable, elegant cuts and ease of movement.',
        _ => '',
      };

  // FV | List available occasions
  List<String> get occasions => male
      ? [
          'Eid',
          'Wedding groom',
          'Wedding guest',
          'Birthday',
          'Graduation',
          'Work / formal event',
          'Sports / training',
          'Everyday',
        ]
      : baseQuestions['Occasion']!;

  // FV | Filter outfits by occasion
  List<String> get outfitTypes {
    if (male) {
      return switch (occasion) {
        'Sports / training' => ['Sportswear'],
        'Wedding groom' || 'Wedding guest' || 'Eid' => [
            traditionalOmaniClothes,
            'Formal suit'
          ],
        'Graduation' => ['Graduation gown'],
        'Work / formal event' => ['Formal suit', 'Casual outfit'],
        'Birthday' => ['Casual outfit', 'Formal suit'],
        'Everyday' => ['Casual outfit'],
        _ => [
            traditionalOmaniClothes,
            'Formal suit',
            'Sportswear',
            'Casual outfit'
          ],
      };
    }
    return switch (occasion) {
      'Bridal dress' => ['Bridal gown', ...femaleRegionalOutfits],
      'Graduation' => ['Graduation gown', 'Graduation dress'],
      'Eid' || 'Wedding guest' => [
          ...femaleRegionalOutfits,
          'Dress',
          'Other outfits'
        ],
      'Birthday' => ['Dress', 'Other outfits'],
      'Everyday' => ['Dress', 'Casual outfit'],
      'Work / formal event' => ['Dress', 'Formal suit'],
      'Sports / training' => ['Sportswear'],
      _ => ['Dress', 'Other outfits'],
    };
  }

  // FV | Adjust options by age group
  List<String> get ageOutfits {
    final variations = switch (occasion) {
      'Bridal dress' => [
          'Contemporary bridal gown',
          'Elegant tailored bridal gown',
          'Classic bridal gown',
          'Timeless bridal gown with comfortable coverage',
        ],
      'Wedding groom' => [
          'Contemporary wedding suit',
          'Elegant wedding suit',
          'Classic wedding suit',
          'Timeless wedding suit with a comfortable cut',
        ],
      'Wedding guest' => male
          ? [
              'Contemporary wedding-guest suit',
              'Elegant wedding-guest suit',
              'Classic wedding-guest suit',
              'Comfortable formal wedding-guest suit'
            ]
          : [
              'Contemporary wedding-guest dress',
              'Elegant wedding-guest dress',
              'Classic wedding-guest dress',
              'Timeless wedding-guest dress with comfortable coverage'
            ],
      'Eid' => [
          'Contemporary Eid outfit',
          'Elegant Eid outfit',
          'Classic Eid outfit',
          'Comfortable festive Eid outfit'
        ],
      'Graduation' => [
          'Contemporary graduation outfit',
          'Elegant graduation outfit',
          'Classic graduation outfit',
          'Comfortable formal graduation outfit'
        ],
      'Birthday' => [
          'Contemporary birthday outfit',
          'Elegant birthday outfit',
          'Classic birthday outfit',
          'Comfortable celebration outfit'
        ],
      'Work / formal event' => [
          'Contemporary tailored outfit',
          'Structured tailored outfit',
          'Classic tailored outfit',
          'Comfortable formal tailoring'
        ],
      'Sports / training' => [
          'Contemporary training outfit',
          'Performance training outfit',
          'Classic training outfit',
          'Comfortable easy-movement training outfit'
        ],
      _ => [
          'Contemporary everyday outfit',
          'Polished everyday outfit',
          'Classic everyday outfit',
          'Comfortable easy-movement everyday outfit'
        ],
    };
    final index =
        baseQuestions['Age group']!.indexOf(answers['Age group'] ?? '');
    return [variations[index < 0 ? 0 : index], 'No preference'];
  }

  // FV | Build questions from previous answers
  Map<String, List<String>> get questions {
    final gender = answers['Gender / clothing style'];
    final type = answers['Outfit type'];
    final bridal = occasion == 'Bridal dress';
    final common = {
      'Gender / clothing style': baseQuestions['Gender / clothing style']!,
      'Age group': baseQuestions['Age group']!,
      'Occasion': occasions,
      if (gender == 'Male' || gender == 'Female') 'Outfit type': outfitTypes,
    };

    if (traditional) {
      return {
        ...common,
        if (male) ...{
          'Headwear': ['Kumma', 'Kumma with Mussar'],
          if (answers['Headwear'] == 'Kumma')
            'Kumma colour': baseQuestions['Favourite colour']!,
          if (answers['Headwear'] == 'Kumma with Mussar') ...{
            'Mussar colour': baseQuestions['Favourite colour']!,
            'Mussar pattern': ['Plain', 'Patterned'],
            if (answers['Mussar pattern'] == 'Patterned')
              'Mussar pattern colour': [
                'Multicoloured',
                ...baseQuestions['Favourite colour']!
              ],
          },
          'Bisht (optional)': ['No bisht', 'Add bisht'],
          if (answers['Bisht (optional)'] == 'Add bisht')
            'Bisht colour': baseQuestions['Favourite colour']!,
        } else ...{
          'Embroidery colour': ['Multicoloured', 'Gold', 'Silver'],
        },
        if (male) 'Fabric': omaniMaleFabrics,
        'Favourite colour': baseQuestions['Favourite colour']!,
        if (!male && type == traditionalOmaniClothes)
          'Sirwal and lihaf colour': baseQuestions['Favourite colour']!,
      };
    }

    if (graduation) {
      return {
        ...common,
        'Gown style': ['Closed academic gown', 'Open academic gown'],
        if (answers['Gown style'] == 'Open academic gown') ...{
          'Under-gown outfit': male
              ? ['Shirt and trousers', 'Formal suit']
              : ['Long dress', 'Blouse and trousers'],
          'Under-gown colour': baseQuestions['Favourite colour']!,
        },
        'Graduation cap': ['Yes', 'No'],
        'Graduation brooch': ['Yes', 'No'],
        'Graduation stole': ['Yes', 'No'],
        'Fabric': ['Matte crepe', 'Matte polyester'],
        'Favourite colour': baseQuestions['Favourite colour']!,
        if (answers['Graduation stole'] == 'Yes')
          'Stole colour': baseQuestions['Favourite colour']!,
        if (answers['Graduation brooch'] == 'Yes')
          'Brooch colour': ['Gold', 'Silver'],
      };
    }

    if (!male &&
        type != 'Casual outfit' &&
        type != 'Formal suit' &&
        type != 'Sportswear') {
      return {
        ...common,
        'Style': switch (occasion) {
          'Bridal dress' => [
              'Classic bridal',
              'Contemporary bridal',
              'Modest bridal',
              'No preference'
            ],
          'Work / formal event' => [
              'Tailored',
              'Classic formal',
              'Minimal',
              'No preference'
            ],
          'Everyday' => ['Casual', 'Minimal', 'Relaxed', 'No preference'],
          'Eid' => ['Festive', 'Classic festive', 'Elegant', 'No preference'],
          'Wedding guest' => [
              'Formal wedding guest',
              'Elegant wedding guest',
              'Modest wedding guest',
              'No preference'
            ],
          'Graduation' => [
              'Polished',
              'Classic formal',
              'Minimal',
              'No preference'
            ],
          _ => baseQuestions['Style']!,
        },
        'Outfit preference': ageOutfits,
        for (final key in [
          'Silhouette',
          'Length',
          'Neckline',
          'Sleeves',
          'Fit',
          'Fabric',
          'Favourite colour',
          'Details'
        ])
          key: bridal && key == 'Length'
              ? ['Floor length', 'Chapel train', 'No preference']
              : occasionOptions(key),
      };
    }
    return {
      ...common,
      'Style': switch (type) {
        'Sportswear' => ['Performance', 'Classic sportswear', 'No preference'],
        'Formal suit' => [
            'Classic formal',
            'Contemporary formal',
            'No preference'
          ],
        _ => ['Classic', 'Casual', 'Formal', 'No preference'],
      },
      'Outfit preference': ageOutfits,
      if (type == 'Formal suit') ...{
        'Suit style': ['Two-piece', 'Three-piece', 'Blazer and trousers'],
        'Lapel': ['Notch', 'Peak', 'Shawl'],
        'Tie': ['Tie', 'Bow tie', 'No tie'],
      } else if (type == 'Sportswear') ...{
        'Activity': ['Gym', 'Running', 'Football', 'Walking'],
        'Sports top': ['T-shirt', 'Long-sleeve top', 'Zip jacket'],
        'Bottoms': ['Shorts', 'Joggers', 'Track trousers'],
      } else if (type == 'Casual outfit') ...{
        'Top': ['T-shirt', 'Polo', 'Shirt', 'Hoodie'],
        'Bottoms': ['Jeans', 'Chinos', 'Shorts'],
        'Sleeves': ['Short sleeves', 'Long sleeves'],
      },
      'Fit': ['Loose', 'Regular', 'Tailored', 'No preference'],
      'Fabric': type == 'Sportswear'
          ? ['Breathable performance fabric', 'Cotton blend', 'No preference']
          : baseQuestions['Fabric']!,
      'Favourite colour': baseQuestions['Favourite colour']!,
    };
  }

  // FV | Customize options for the occasion
  List<String> occasionOptions(String key) {
    if (occasion == 'Graduation') {
      return switch (key) {
        'Sleeves' => ['Long sleeves'],
        'Length' => ['Long'],
        'Details' => ['Minimal'],
        'Fabric' => ['Crepe', 'Cotton blend'],
        _ => baseQuestions[key]!,
      };
    }
    if (occasion == 'Work / formal event') {
      return switch (key) {
        'Silhouette' => ['Sheath', 'A-line', 'No preference'],
        'Length' => ['Midi', 'Long', 'No preference'],
        'Neckline' => ['Round neck', 'V-neck', 'High neck', 'No preference'],
        'Sleeves' => ['Short sleeves', 'Long sleeves', 'No preference'],
        'Fabric' => ['Crepe', 'Cotton', 'Cotton blend', 'No preference'],
        'Details' => ['Minimal', 'No preference'],
        _ => baseQuestions[key]!,
      };
    }
    if (occasion == 'Everyday') {
      return switch (key) {
        'Silhouette' => ['Sheath', 'A-line', 'No preference'],
        'Fabric' => ['Cotton', 'Linen', 'Crepe', 'No preference'],
        'Details' => ['Minimal', 'No preference'],
        _ => baseQuestions[key]!,
      };
    }
    return baseQuestions[key]!;
  }

  // FV | Validate choices before review
  void review() {
    if (!formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => reviewing = true);
  }

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => PrototypePage(
            title: reviewing ? 'Your Clothing Design' : 'Design Clothes',
            child: Column(children: [
              const PrototypeLogo(width: 160, symbolOnly: true),
              const SizedBox(height: 16),
              PrototypePanel(
                  radius: 30,
                  padding: 20,
                  child: reviewing ? summary() : questionnaire()),
              const SizedBox(height: 20),
              if (reviewing) ...[
                PrototypeButton('Create design', onPressed: () {
                  final details = designDetails;
                  // FV | Select traditional outfit references
                  final templates = traditional
                      ? omaniReferencePaths(male, details)
                      : <String>[];
                  final rules = traditional
                      ? omaniProductInstructions(male, details)
                      : '';
                  final selectedDress = traditional
                      ? (male
                          ? selectOmaniMaleReference(details)
                          : selectOmaniFemaleReference(details))
                      : selectDesignDressReference(details);
                  final graduationInstructions =
                      graduation ? graduationRules : '';
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => AiGenerationScreen(
                                title: 'Design Clothes',
                                twoPiece: answers.containsKey('Bottoms') ||
                                    answers['Outfit type'] == 'Formal suit',
                                avatarGender: male
                                    ? AvatarGender.male
                                    : AvatarGender.female,
                                compactDesignResult: true,
                                dressReference: selectedDress,
                                outfitDetails: [
                                  graduationInstructions,
                                  if (traditional) rules,
                                  if (!traditional && !graduation)
                                    designCategoryInstructions(details),
                                  if (selectedDress != null)
                                    selectedDress.description,
                                ].join(' '),
                                photos: templates,
                                preferredColour: answers['Favourite colour'],
                                prompt:
                                    '${selectedDress == null ? '' : 'The first image is the single selected garment reference: ${selectedDress.description}. Match its cut and details closely while applying the user preferences; output only one outfit. '} '
                                    '${templates.isEmpty ? '' : 'Reference image 0 shows the Omani garment cut and embroidery. The next reference is a real headwear photograph and is authoritative for the selected kumma or mussar shape. Use it only for headwear, never copy its face, display stand or background. The selected plain mussar option overrides any motifs in that photograph. Preserve all mandatory Omani construction and embroidery from the reference; only recolour the fabric and embroidery as selected. Do not reinterpret the regional style. Ignore the reference models’ faces. '} '
                                    'Create a photorealistic studio product photograph of ONLY the complete outfit, ${designMannequinInstructions(male)} ${graduation ? 'No jewellery except the graduation brooch if selected. No embroidery, lace or beading.' : 'No jewellery.'} Real fabric texture, realistic stitching and folds, not CGI, cartoon or illustration. Show every garment fully, including trousers and scarf when part of the outfit. Preserve the reference cut and embroidery placement. Soft neutral background, no text. Design preferences: ${details.entries.map((e) => '${e.key}: ${e.value}').join('; ')}.',
                              )));
                }),
                const SizedBox(height: 12),
                PrototypeButton('Edit choices',
                    onPressed: () => setState(() => reviewing = false)),
              ] else
                PrototypeButton('Review design', onPressed: review),
            ]),
          ));

  // FV | Display design questions
  Widget questionnaire() => Form(
      key: formKey,
      child: Column(
        key: ValueKey(formRevision),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (graduation)
            const AppText(
                'Long sleeves and a loose, long academic gown; no embroidery.'),
          if (lockedRegional)
            const AppText(
                'The regional cut, fabric and embroidery are included automatically from your references. Only colours can be changed.'),
          for (final question in questions.entries) ...[
            Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: AppText(question.key,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            if (question.key == 'Favourite colour' ||
                question.key == 'Sirwal and lihaf colour')
              FavouriteColourStrip(
                selected: answers[question.key],
                onChanged: (value) => setState(() {
                  answers[question.key] = value;
                  formRevision++;
                }),
              ),
            if (question.key == 'Style')
              FormField<String>(
                initialValue: answers[question.key],
                validator: (value) =>
                    value == null ? 'Please select a style' : null,
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                        builder: (context, constraints) => Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: question.value.map((value) {
                                final selected = answers[question.key] == value;
                                return SizedBox(
                                  width: (constraints.maxWidth - 12) / 2,
                                  height: 88,
                                  child: Semantics(
                                    selected: selected,
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: selected
                                            ? const Color(0xFF85465F)
                                            : AppColors.field(context,
                                                const Color(0xFFF5F5F5)),
                                        foregroundColor: selected
                                            ? Colors.white
                                            : AppColors.ink(context,
                                                const Color(0xFF382331)),
                                        side: BorderSide(
                                            color: selected
                                                ? const Color(0xFF85465F)
                                                : const Color(0xFFE5CED7),
                                            width: selected ? 2 : 1),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                        textStyle: const TextStyle(
                                            fontFamily: 'TimesNewRoman',
                                            fontSize: 21,
                                            fontWeight: FontWeight.bold),
                                      ),
                                      onPressed: () {
                                        field.didChange(value);
                                        setState(() =>
                                            answers[question.key] = value);
                                      },
                                      child: AppText(value,
                                          textAlign: TextAlign.center),
                                    ),
                                  ),
                                );
                              }).toList(),
                            )),
                    if (field.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: AppText(field.errorText!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<String>(
                key: ValueKey(question.key),
                initialValue: answers[question.key],
                isExpanded: true,
                decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.field(context),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12)),
                hint: const AppText('Select an option'),
                items: question.value
                    .map((value) =>
                        DropdownMenuItem(value: value, child: AppText(value)))
                    .toList(),
                onChanged: (value) => setState(() {
                  if (question.key == 'Gender / clothing style' &&
                      value != answers[question.key]) {
                    answers.removeWhere((key, _) => key != 'Age group');
                    dressReference = null;
                  }
                  if (value != null) answers[question.key] = value;
                  if (!outfitTypes.contains(answers['Outfit type'])) {
                    answers.remove('Outfit type');
                    if ((male ||
                            answers['Gender / clothing style'] == 'Female') &&
                        outfitTypes.length == 1) {
                      answers['Outfit type'] = outfitTypes.single;
                    }
                  }
                  if (traditional ||
                      graduation ||
                      rankedDressReferences(answers).isEmpty) {
                    dressReference = null;
                  }
                  if (question.key == 'Gender / clothing style' ||
                      question.key == 'Outfit type' ||
                      question.key == 'Age group' ||
                      question.key == 'Occasion' ||
                      question.key == 'Gown style' ||
                      question.key == 'Graduation stole' ||
                      question.key == 'Graduation brooch' ||
                      question.key == 'Headwear' ||
                      question.key == 'Mussar pattern' ||
                      question.key == 'Bisht (optional)') {
                    final valid = questions;
                    answers.removeWhere((key, value) =>
                        !valid.containsKey(key) ||
                        !valid[key]!.contains(value));
                    formRevision++;
                  }
                }),
                validator: (value) => question.key.contains('(optional)') ||
                        value != null ||
                        (answers['Style'] == 'No preference' &&
                            questions.keys.toList().indexOf(question.key) >
                                questions.keys.toList().indexOf('Style'))
                    ? null
                    : tr('Please select an option'),
              ),
            if (question.key == 'Outfit type' && traditional)
              AppText(male
                  ? 'Ankle-length dishdasha and embroidered kumma'
                  : answers['Outfit type'] == dhofariClothes
                      ? 'Velvet outfit with embroidery and a long train'
                      : answers['Outfit type'] == mukhawarClothes
                          ? 'Embroidered flowing dress with matching scarf'
                          : 'Below-knee dress, sirwal trousers and lihaf shawl'),
            const SizedBox(height: 18),
          ],
        ],
      ));

  // FV | Review the design before generation
  Widget summary() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (graduation)
          const AppText(
              'Long sleeves and a loose, long academic gown; no embroidery.'),
        if (lockedRegional)
          const AppText(
              'The regional cut, fabric and embroidery are included automatically from your references. Only colours can be changed.'),
        for (final question in questions.keys)
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(question,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    AppText(answers[question] ?? 'Not specified'),
                  ])),
      ]);
}
