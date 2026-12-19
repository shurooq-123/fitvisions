import 'measurement_avatar.dart';

import 'avatar_gender.dart';
export 'avatar_gender.dart';

enum AvatarViewAngle {
  front('Front', 'straight from the front, with both shoulders facing camera'),
  right('Right',
      'in a true right-side profile, turned 90 degrees from the front'),
  back('Back',
      'straight from the back, turned 180 degrees away from the camera'),
  left('Left', 'in a true left-side profile, turned 90 degrees from the front');

  const AvatarViewAngle(this.label, this.direction);
  final String label;
  final String direction;
}

const _blankAvatarFace =
    'Keep the complete human head, with a smooth, blank face in the same skin tone. '
    'No visible eyes, eyebrows, nose, mouth, facial hair, blur or mask.';

// FV | Request a specific viewing angle
String cloudAvatarAnglePrompt(AvatarViewAngle angle,
        {required bool hasPortrait}) =>
    'Show the same full-body avatar in reference image 0 ${angle.direction}. '
    'Change only the camera viewpoint. Preserve the head, body size, abdomen, '
    'shoulder width, proportions, outfit cut, sleeves, hem, color and fabric. '
    'Keep both feet and the entire head visible against the same flat blush pink background (#FAF0F3). '
    '${angle == AvatarViewAngle.back ? 'Show the back of the head and outfit; the face and front neckline must be out of view. ' : ''}'
    '${hasPortrait ? 'Reference image 1 is the ORIGINAL portrait and the sole authority for facial identity. Preserve its facial features wherever visible from this angle; image 0 controls only body, clothing and pose.' : _blankAvatarFace} '
    'One avatar, no labels and no extra objects.';

String avatarPrompt(Map<String, String> measurements,
        {bool clothing = false, bool person = false}) =>
    'A polished 3D-rendered full-body adult fashion avatar, a stylized digital character with smooth CGI materials and studio lighting, NOT a photograph of a real person. '
    'Standing head to feet, flat blush pink background (#FAF0F3), fully clothed in a modest outfit. '
    'Approximate body proportions: ${measurements.entries.map((e) => '${e.key} ${e.value} ${e.key == 'Weight' ? 'kg' : 'cm'}').join(', ')}. '
    'Use these numbers as visual guidance, do not display numbers or text. '
    '${clothing ? 'Dress the avatar in the garment from reference image 0, keeping its design and colours.' : 'Use a simple neutral outfit.'} '
    '${person ? 'Use the appearance from reference image ${clothing ? 1 : 0}, translated into the 3D character style.' : 'Invent a neutral synthetic adult character, no real person identity or photograph.'}';
// FV | Describe body proportions from measurements
String cloudMeasuredAvatarPrompt(
  Map<String, String> measurements, {
  required AvatarGarment? garment,
  required bool hasClothing,
  required bool hasPortrait,
  AvatarGender? gender,
  bool hasMeasurementGuide = false,
  bool secondPiece = false,
  bool bodyReference = false,
  String? size,
  String changes = '',
}) {
  final height = double.parse(measurements['Height']!);
  final chest = double.parse(measurements['Chest']!);
  final waist = double.parse(measurements['Waist']!);
  final hips = double.parse(measurements['Hips']!);
  final shoulder = measurements['Shoulders'];
  final shape = regionalFit(measurements) +
      (waist >= 106 && hips >= 122 && chest >= 116
          ? 'Plus-size adult. Relaxed sloping shoulders, rounded lower abdomen. Avoid a V-torso, shoulder pads and a pinched waist. '
          : '');
  final build = regionalShape(measurements) +
      'Match sleeves, upper arms and hands to upper build, thighs and calves to hips. Show belly projection and seat through natural fabric drape. ' +
      (hasPortrait ? '' : 'Reflect overall fullness in neck and cheeks. ') +
      switch (waist) {
        >= 122 =>
          'A distinctly very full build with a large abdomen, with independently measured chest, shoulders and hips, matching the reference silhouette.',
        >= 114 =>
          'A very full build with a prominent abdomen visible from the front and in profile.',
        >= 106 => 'A visibly full build with a strongly rounded abdomen.',
        >= 98 => 'A full build with a clearly projecting abdomen.',
        >= 90 => 'A moderately full build with a visibly rounded abdomen.',
        >= 82 =>
          'A slightly full build with a gently rounded abdomen and subtle fullness at the abdomen only.',
        >= 72 => 'A medium waist with the given torso proportions.',
        _ => 'A slimmer waist with the given torso proportions.',
      };
  final stature = switch (height) {
    < 145 => 'A very short adult with visibly short stature and shorter limbs.',
    < 160 => 'A short adult with proportionately shorter limbs.',
    < 180 => 'An adult of medium stature.',
    < 195 => 'A tall adult with visibly longer limbs.',
    _ =>
      'A very tall adult with long legs and an elongated full-body silhouette.',
  };
  // The shape guide uses a fixed 250 cm frame with an 86% vertical drawing area.
  final framePercent = (height * .86 / 250 * 100).round();
  final framing = statureShape(height, chest, waist, hips) +
      'Use a consistent full-body camera scale and ground line. '
          'From crown to soles the subject should occupy about $framePercent% of the image height. '
          'Keep the surrounding blank space and do not crop or enlarge short subjects to fill the frame. ';
  final outfit = switch (garment) {
    AvatarGarment.separates =>
      'A separate shirt and trousers, with two distinct trouser legs.',
    AvatarGarment.dress =>
      'A knee-length dress with one continuous skirt. No trouser legs.',
    AvatarGarment.longDress =>
      'A full-length dress with one continuous skirt from waist to hem. No trouser legs.',
    AvatarGarment.robe =>
      'A full-length robe or abaya with one continuous body panel. No trouser legs.',
    null =>
      'Read the garment type and length from the outfit photo. Match the construction and hem. Keep a dress or robe as one continuous skirt or panel; reproduce shorts or trousers only when the outfit includes them.',
  };
  final syntheticIdentity = gender != null
      ? 'Use a realistic fictional adult ${gender.subject} with a smooth, blank face without eyes, nose or mouth.'
      : !hasPortrait &&
              (garment == AvatarGarment.dress ||
                  garment == AvatarGarment.longDress)
          ? 'Use a synthetic adult woman for this dress fitting. $_blankAvatarFace'
          : _blankAvatarFace;
  String relative(double value) => (100 * value / height).toStringAsFixed(1);
  if (bodyReference) {
    return 'Generate ONE realistic full-body adult ${gender?.subject ?? 'human'} for a fashion fitting. $shape'
        '${hasMeasurementGuide ? 'Reference image ${hasPortrait ? 1 : 0} is the measured body-shape guide with front and side views of the same body. Use both as geometry references, particularly the abdomen depth in profile. Output one front-facing person only. ' : ''}'
        '$stature $framing'
        '$build Make regional differences clearly visible without changing unrelated areas. '
        'Show the natural abdomen shape and waist width in a straight front pose, '
        'with both arms relaxed away from the sides. Wear a plain fitted charcoal T-shirt and trousers. '
        'Head to toe, flat blush pink background (#FAF0F3), no text. Entered measurements: height $height cm, '
        'chest circumference $chest cm, waist and abdomen circumference $waist cm, '
        'hip circumference $hips cm, '
        '${shoulder == null ? 'shoulder width proportional to the chest' : 'shoulder width across the back $shoulder cm'}. '
        '${size == null ? '' : 'Chart size $size. The measurements take priority. '}'
        'Preserve the measured proportions. No slimming, cinched waist, shaping garments, or stylization. '
        '${hasPortrait ? 'Reference image 0 is the face only. Preserve the same person: face shape, eyes, eyebrows, nose, lips, skin tone and distinctive facial features. Do not substitute a generic face or beautify it into another identity. Ignore its clothing, pose and body shape.' : syntheticIdentity}';
  }
  final garmentReplacement = secondPiece
      ? 'VIRTUAL TRY-ON. Dress the measured person in image 0 in BOTH distinct pieces from images 1 and 2. Identify the upper and lower item by their actual cuts regardless of order. Use the shirt or jacket on the torso and trousers, shorts or skirt below. Show both on the same person. Copy each piece exactly, including its fabric, print, colour and length. Ignore backgrounds, people and unrelated garments. No collage or extra people. '
      : hasClothing
          ? 'VIRTUAL TRY-ON. Image 0 supplies the person and exact body shape only. '
              'Image 1 supplies the entire visible outfit and garment silhouette. '
              'Replace every visible garment from image 0 with the complete outfit in image 1. '
              'Copy where the garment begins and ends on the body. '
              'If image 1 shows one long garment with an unbroken hem across both legs, '
              'keep that single continuous panel all the way to its original hem. '
              'There must be no visible trouser seams, separate legs, drawstring, or waistband from the fitting outfit. '
              'If image 1 actually shows trousers or shorts, copy those instead. '
              'Do not merely recolour or redraw the fitting clothes. '
          : '';
  return '${garmentReplacement}Edit reference image 0 in place. It shows the complete person to dress. $shape'
      '${hasPortrait ? 'Image 0 controls BODY GEOMETRY AND POSE ONLY, never facial identity. Any invented face in image 0 must be replaced with the original portrait face.' : 'Preserve the blank face from image 0.'} Preserve pose, shoulder width, chest volume, abdominal depth, hip width and leg fullness. '
      'Change only the clothes, leaving the same body underneath. '
      'The selected avatar is an adult ${gender?.subject ?? 'person'}. Preserve this gender and all entered measurements even for unisex clothing. Never infer the avatar gender or body dimensions from the garment or its model. '
      '$stature $framing'
      'Retain the complete outfit and both feet in frame. '
      'Return one realistic full-body adult fashion avatar wearing the outfit, '
      'seen from head to toe straight from the front, arms relaxed '
      'and away from the waist. Flat blush pink background (#FAF0F3), consistent lighting and no text. '
      'Fit the body to these input measurements in centimeters. '
      'Height $height cm. Chest circumference $chest cm. '
      'Waist and abdomen circumference $waist cm. Hip circumference $hips cm. '
      '${shoulder == null ? 'Keep the shoulders consistent with the chest.' : 'Shoulder width across the back $shoulder cm.'} '
      'Chest, waist and hip circumferences are ${relative(chest)}%, ${relative(waist)}%, and ${relative(hips)}% of the height. '
      'These are circumferences, not widths across the front. '
      '${size == null ? '' : 'Selected chart size $size. The entered numbers take priority over the label. '}'
      '$build Preserve those proportions under the clothing and in the silhouette. '
      'Do not slim the body, pull in the abdomen, narrow the shoulders, or hide the torso in a baggy garment. '
      '${secondPiece ? '' : hasClothing ? 'Read the garment type and length from the outfit photo. Keep a dress as one continuous skirt. The uploaded clothing photo overrides generic garment labels: copy its actual pieces, cut, fabric, patterns and hem exactly; do not invent a substitute outfit.' : outfit} '
      '${secondPiece ? '' : hasClothing ? 'Reference image 1 is the outfit only. Preserve its color, pattern, neckline, sleeves, and hem. Ignore any person or body in that reference.' : 'Use a simple neutral outfit.'} '
      '${hasPortrait ? 'Reference image ${secondPiece ? 3 : hasClothing ? 2 : 1} is the original personal face photo. Preserve that same identity, face shape, eyes, eyebrows, nose, lips and skin tone on the avatar. Use it for facial identity only; keep the measured body from image 0. The clothing reference exclusively controls headwear IF any is visible in it. Retain that exact headwear on this person; otherwise add none. A bare head in the portrait cannot remove headwear present in the clothing reference. Preserve the original portrait facial proportions and distinctive features without beautifying, averaging, changing age or substituting a generic face. Do not replace the face with a generic model or the clothing-reference person.' : _blankAvatarFace} '
      '${changes.isEmpty ? '' : 'Requested garment changes: $changes.'}';
}

// FV | Match accessories to traditional outfits
String tryOnAccessoryInstructions(String context) {
  final selected = context.toLowerCase();
  if (selected.contains('graduation') || selected.contains('تخرج')) {
    return 'Graduation outfit only. No jewellery, mafraq, necklaces, bangles, rings, traditional headwear or embroidery. Preserve only graduation items present in the clothing reference.';
  }
  if (['omani', 'dhofari', 'mukhawar', 'عماني', 'ظفاري', 'مخور']
      .any(selected.contains)) {
    return regionalTryOnAccessories;
  }
  return 'Do not add jewellery or traditional accessories to ordinary, formal, casual or graduation clothing. Only if the clothing reference clearly shows an Omani, Dhofari or mukhawar traditional outfit may matching regional jewellery and sheila be added. If uncertain, add no accessories. Never add embroidery or change the garment category.';
}

const regionalTryOnAccessories =
    'Only with the selected traditional Omani, Dhofari or mukhawar outfit, add matching mafraq, necklace, banajri and rings, and a coordinated sheila without hiding embroidery. '
    'Preserve ONLY the construction of the selected reference, never combine regional outfits. For the female Omani three-piece outfit the embroidered lihaf matches the sirwal. '
    'Do not add these accessories to graduation, casual, western or ordinary formal clothing. Photorealistic fabric and proportions.';

// FV | Describe height relative to body width
String statureShape(double height, double chest, double waist, double hips) {
  final widest = [chest, waist, hips].reduce((a, b) => a > b ? a : b);
  if (height < 160 && widest / height >= .70) {
    return 'Widest torso circumference is ${(100 * widest / height).toStringAsFixed(1)}% of stature. Short, broad, full-bodied adult. Keep a compact torso, short legs and substantial width relative to height. No elongated fashion-model proportions. ';
  }
  return '';
}

// FV | Describe the requested changes
String avatarRefitPrompt(Map<String, String> before, Map<String, String> after,
    bool reshape, String changes, bool portrait) {
  final instructions = StringBuffer(
      'Edit the single dressed avatar in image 0. Preserve identity, face, pose, camera scale, ground line and background. ');
  if (reshape) {
    double value(String key) => double.parse(after[key]!);
    instructions.write(
        'Image 1 controls body geometry ONLY. Match its front silhouette and side depth. Ignore its clothes and do not render the guide. Show one front view. ');
    instructions.write(regionalShape(after));
    instructions.write(statureShape(
        value('Height'), value('Chest'), value('Waist'), value('Hips')));
    for (final key in ['Height', 'Chest', 'Waist', 'Hips', 'Shoulders']) {
      final old = double.tryParse(before[key] ?? '');
      if (!after.containsKey(key)) {
        if (key == 'Shoulders')
          instructions
              .write('Use natural shoulder width proportional to chest. ');
        continue;
      }
      final target = value(key);
      final label = key == 'Shoulders' ? 'Shoulder width across the back' : key;
      instructions.write('$label $target cm. ');
      if (old != null && old > 0 && old != target) {
        instructions.write(
            'Change $key from $old to $target cm, scale by ${(target / old).toStringAsFixed(4)}. ');
      }
    }
    instructions.write(
        'Chest, waist and hips are circumferences. Keep unchanged dimensions fixed in cm. Fit the same garment naturally over the new shape. ');
  } else {
    instructions.write('Keep body shape and height unchanged. ');
  }
  if (portrait)
    instructions
        .write('Image ${reshape ? 2 : 1} supplies facial identity only. ');
  if (changes.isNotEmpty)
    instructions.write('Apply only these explicit clothing edits: $changes. ');
  instructions.write(
      'Lock every other garment detail from image 0: exact pieces, cut, relative hem length, neckline, sleeves, fabric, colors, print, embroidery placement, headwear and accessories. No redesign, additions, labels or text.');
  return instructions.toString();
}

// FV | Describe differences between body regions
String regionalShape(Map<String, String> values) {
  final text = StringBuffer(
      'Shape each region independently. Never scale the entire body from waist size. ');
  for (final (a, b) in [
    ('Waist', 'Chest'),
    ('Waist', 'Hips'),
    ('Chest', 'Hips')
  ]) {
    final delta = double.parse(values[a]!) - double.parse(values[b]!);
    if (delta.abs() < 0.01) {
      text.write('$a and $b have equal girth. ');
    } else {
      text.write(
          '${delta > 0 ? a : b} circumference exceeds ${delta > 0 ? b : a} by ${delta.abs().toStringAsFixed(1)} cm. ');
    }
  }
  return '${text}Respect the shoulder span separately. Preserve these contrasts in the visible fabric drape. ';
}

String regionalFit(Map<String, String> values) {
  final chest = double.parse(values['Chest']!);
  final waist = double.parse(values['Waist']!);
  final hips = double.parse(values['Hips']!);
  final shoulders = double.tryParse(values['Shoulders'] ?? '');
  final height = double.parse(values['Height']!);
  return [
    if (chest <= 87 && waist <= 69 && hips <= 93)
      'Very slim adult, slender arms and legs.',
    if (chest >= 108) 'Full chest and substantial upper arms.',
    if (waist >= 98)
      'Show a rounded belly below the waist, visible through the front drape.',
    if (hips >= 114) 'Full seat, thighs and calves.',
    if (shoulders != null)
      'Shoulder span is ${(100 * shoulders / height).toStringAsFixed(1)} percent of standing height, independent of belly width.',
    'Keep loose cuts. Show volume with seams and folds, not inflated sleeves. '
  ].join(' ');
}
