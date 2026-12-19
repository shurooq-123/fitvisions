// Illustrative adult presets, not universal clothing sizes or medical measurements.
const bodySizeRows = <List<String>>[
  ['XS', '81', '63', '87'],
  ['S', '87', '69', '93'],
  ['M', '93', '75', '99'],
  ['L', '100', '82', '106'],
  ['XL', '108', '90', '114'],
  ['XXL', '116', '98', '122'],
  ['XXXL', '124', '106', '130'],
  ['4XL', '132', '114', '138'],
  ['5XL', '140', '122', '146'],
];

// Fixed FitVisions avatar presets: chest, waist, hips, shoulder width in cm.
// FV | Define avatar sizes from XS to 5XL
const avatarSizeRows = <List<String>>[
  ['XS', '81', '63', '87', '36'],
  ['S', '87', '69', '93', '38'],
  ['M', '93', '75', '99', '40'],
  ['L', '100', '82', '106', '42'],
  ['XL', '108', '90', '114', '44.5'],
  ['XXL', '116', '98', '122', '47.5'],
  ['XXXL', '124', '106', '130', '50.5'],
  ['4XL', '132', '114', '138', '53.5'],
  ['5XL', '140', '122', '146', '56.5'],
];
const avatarMinimumHeight = 50.0;

Map<String, double> bodySizeMidpoints(List<String> row) => {
      for (var i = 1; i < row.length; i++)
        ['Chest', 'Waist', 'Hips', 'Shoulders'][i - 1]: _presetValue(row[i]),
    };

double _presetValue(String cell) {
  final bounds = cell.split('–').map(double.parse).toList();
  return (bounds.first + bounds.last) / 2;
}

// FV | Convert a size into measurements
Map<String, String> bodySizePreset(String size, double heightCm) {
  final row = bodySizeRows.firstWhere((row) => row.first == size);
  return {
    'Height': heightCm.toString(),
    ...bodySizeMidpoints(row)
        .map((key, value) => MapEntry(key, value.toString())),
  };
}

// FV | Set measurement limits in centimeters
const measurementLimits = <String, (double, double)>{
  'Height': (50, 250),
  'Chest': (81, 140),
  'Waist': (63, 122),
  'Hips': (87, 146),
  'Shoulders': (36, 70),
};
// FV | Explain invalid measurements
String? measurementError(String key, String? raw) {
  final range = measurementLimits[key];
  if (range == null || (key == 'Shoulders' && (raw ?? '').trim().isEmpty))
    return null;
  final n = double.tryParse(raw ?? '');
  if (n == null || !n.isFinite || n < range.$1 || n > range.$2) {
    return '${range.$1}–${range.$2} cm';
  }
  return null;
}

bool completeBodyMeasurements(Map<String, String> values) => [
      'Height',
      'Chest',
      'Waist',
      'Hips'
    ].every((key) => measurementError(key, values[key]) == null);
// FV | Check all required measurements
bool validAvatarMeasurements(Map<String, String> values) =>
    completeBodyMeasurements(values) &&
    measurementError('Shoulders', values['Shoulders']) == null;

// A plausibility hint, separate from required fields and numeric limits.
bool unusualAvatarProportions(Map<String, String> values) {
  if (!validAvatarMeasurements(values)) return false;
  double read(String key) => double.tryParse(values[key] ?? '') ?? 0;
  final height = read('Height');
  final shoulders = read('Shoulders');
  return shoulders > height * .40 ||
      shoulders > read('Chest') * .62 ||
      read('Waist') > height ||
      read('Hips') > height * 1.15 ||
      read('Chest') > height * 1.10 ||
      read('Waist') > read('Chest') * 1.4;
}
