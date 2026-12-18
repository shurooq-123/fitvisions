/// Product display only: fixed proportions, independent of avatar measurements.
String designMannequinInstructions(bool male) =>
    'Display the complete outfit on a realistic full-body display mannequin with a complete head. '
    // FV | Keep the mannequin face featureless
    'The face is smooth and featureless: no eyes, eyebrows, nose, mouth or facial hair. '
    '${male ? 'Use a male-proportioned mannequin with a smooth head.' : 'Use a female-proportioned mannequin; neat natural-looking hair is allowed, tucked under headwear when present.'} '
    // FV | Use standard display proportions
    'Use consistent standard adult display proportions and a fixed neutral pose, independent of user body measurements. '
    'Show no measurement labels. This is a product mannequin, not a real person. '
    // FV | Place headwear on the mannequin
    'Wear selected headwear naturally and snugly ON the mannequin head, never detached, on the floor, beside the body, floating or on a separate stand. Keep the whole head, garment hem and feet in frame.';
