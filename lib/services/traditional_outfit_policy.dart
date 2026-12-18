/// Category-neutral guard shared by generation, editing and recommendations.
/// Detailed regional construction belongs only to the selected outfit prompt.
const traditionalOutfitPolicy =
    // FV | Preserve the selected outfit category
    'OUTFIT CATEGORY LOCK: Preserve ONLY the explicitly selected garment category and the supplied clothing reference. '
    'Do not introduce garments, headwear, accessories or regional construction from another category. '
    'The selected outfit and clothing reference take priority over the occasion or portrait clothing. '
    'When the selected outfit is traditional, retain its specified pieces, hem, sleeves and decoration. '
    // FV | Limit edits to the requested changes
    'When editing, preserve the original garment identity and change only requested attributes.';
