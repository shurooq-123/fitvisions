String designEditInstructions(String description, Map<String, String> colours) {
  final requested = description.trim();
  return [
    // FV | Apply requested design changes
    if (requested.isNotEmpty)
      'Apply these requested visual changes to the image: $requested.',
    // FV | Keep top and bottom colors separate
    if (colours.containsKey('Top') || colours.containsKey('Bottoms'))
      'Treat the upper garment (Top) and the lower garment (Bottoms, including a skirt or trousers) as separate regions. Recolour only the specified region(s), never transfer colour between pieces.',
    for (final entry in colours.entries)
      'Set the ${entry.key} colour to ${entry.value}.',
    if (requested.isNotEmpty)
      'Apply the described changes as well as any selected colour. For traditional clothing the original regional construction takes priority over the description: never change its garment category, pieces, length, sleeves or embroidery placement. Change only requested colours and fit. For other clothing, preserve details not affected by the requested changes.',
    if (requested.isEmpty && colours.isNotEmpty)
      'This is a colour-only edit. Preserve the person, face, skin tone, body proportions, garment cut, fabric texture, embroidery and background. Keep unselected garments unchanged; do not add missing garments.',
  ].join(' ');
}
