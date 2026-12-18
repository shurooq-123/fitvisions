import '../services/app_language.dart';
import 'package:flutter/material.dart';

class FavouriteColourStrip extends StatelessWidget {
  const FavouriteColourStrip(
      {super.key, required this.selected, required this.onChanged});
  final String? selected;
  final ValueChanged<String> onChanged;
  static const colours = <String, Color>{
    'Black': Colors.black,
    'White': Colors.white,
    'Navy': Color(0xFF182B50),
    'Blue': Colors.blue,
    'Green': Colors.green,
    'Red': Colors.red,
    'Pink': Colors.pink,
    'Purple': Colors.purple,
    'Beige': Color(0xFFD8C4A4),
    'Brown': Colors.brown,
    'Grey': Colors.grey,
    'Teal': Colors.teal,
    'Gold': Color(0xFFD4AF37),
    'Dusty rose': Color(0xFFC48693),
    'Blush': Color(0xFFEBC4CE),
    'Mauve': Color(0xFFA67B99),
    'Lavender': Color(0xFFB8A0D8),
    'Plum': Color(0xFF673450),
    'Burgundy': Color(0xFF781F3C),
    'Sage': Color(0xFF9CAA8B),
    'Emerald': Color(0xFF147D64),
    'Olive': Color(0xFF798044),
    'Mint': Color(0xFFB9DDCD),
    'Sky blue': Color(0xFF9BC9E3),
    'Petrol blue': Color(0xFF246477),
    'Ivory': Color(0xFFF5EEDC),
    'Champagne': Color(0xFFE7D2B0),
    'Caramel': Color(0xFFB98250),
    'Mocha': Color(0xFF806153),
    'Peach': Color(0xFFF1B99C),
    'Terracotta': Color(0xFFBB6B50),
    'Mustard': Color(0xFFCBA338),
    'Orange': Color(0xFFE48A38),
    'Silver': Color(0xFFBDC2CB),
  };
  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppText('Swipe to see more colours',
                  style: TextStyle(fontSize: 12)),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final entry in colours.entries)
                    Semantics(
                        button: true,
                        selected: selected == entry.key,
                        label: entry.key,
                        child: Tooltip(
                            message: entry.key,
                            child: SizedBox(
                              width: 48,
                              height: 52,
                              child: InkWell(
                                key: ValueKey('colour-swatch-${entry.key}'),
                                borderRadius: BorderRadius.circular(26),
                                // FV | Apply the selected color
                                onTap: () => onChanged(entry.key),
                                child: Center(
                                    child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                      color: entry.value,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: selected == entry.key
                                              ? const Color(0xFF51227D)
                                              : Colors.black26,
                                          width:
                                              selected == entry.key ? 3 : 1)),
                                  child: selected == entry.key
                                      ? Icon(Icons.check,
                                          size: 23,
                                          color:
                                              entry.value.computeLuminance() >
                                                      .45
                                                  ? Colors.black
                                                  : Colors.white)
                                      : null,
                                )),
                              ),
                            ))),
                ]),
              ),
              const SizedBox(height: 8),
            ],
          ));
}
